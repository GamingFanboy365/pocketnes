# GBA hardware compatibility checklist

A homebrew or ported GBA game that plays in an emulator can still show a
white screen, hang or lose saves on a real GBA with a flash cart. This file
lists what has to be right for real hardware, what was done for this port,
and how to test it, so it can be handed to whoever works on this or another
GBA project (a person, or Claude in a new session) before a release.

This file is released under CC0 1.0, like the rest of this repository's own
code: copy it into any project.

## How to use it in a new session

Put this file in the project (or paste it) and ask: "Go through
docs/GBA-HARDWARE-CHECKLIST.md item by item against this project. For each
item, say whether the project handles it, show where, and fix what it
doesn't. Then run the tests in its last section." Ask for that before every
release, and again after any change to start-up code, the linker script,
the save code, interrupts or the build flags.

## 1. The cartridge header

The BIOS refuses to start a cartridge whose header is wrong, and on
hardware it does that silently (a frozen or white screen after the logo,
or no logo at all). Emulators often start it anyway.

| Offset | What | Must be |
|---|---|---|
| 0x00 | entry point | an ARM branch to the start-up code |
| 0x04-0x9F | boot logo | Nintendo's 156 bytes, exactly |
| 0xA0-0xAB | title | uppercase ASCII, zero-padded |
| 0xAC-0xAF | game code | four characters |
| 0xB2 | fixed value | 0x96 |
| 0xB3 | unit code | 0x00 |
| 0xBD | complement check | `-(sum of 0xA0..0xBC) - 0x19`, low byte |

Fix it after every build: `gbafix`, or a build step that writes it (this
port's `tools/make_cartridge.py` does). A header that was right before the
last build step can be wrong after it, so check the final file, not an
intermediate one.

## 2. Start-up state

A cartridge isn't always started by the BIOS from power-on. A flash cart's
menu starts it after running its own code, and may leave the display, DMA,
timers, sound and interrupts set up its own way. Emulators usually start
with everything cleared.

The start-up code should, before anything else: turn interrupts off
(IME = 0), stop all four DMA channels and the timers, blank the display,
clear the background, window, blend and mosaic registers, reset the sound
registers, set the stack pointers for IRQ and system modes itself, copy
the initialised data and IWRAM code into RAM, and clear the zeroed data.
It must not assume any register or RAM starts at zero.

This port does that in `gba/crt0.S` and `HardwareReset()` in `gba/main.c`
rather than calling the BIOS's RegisterRamReset.

## 3. Cartridge speed (WAITCNT)

Retail games set the ROM to 3/1 wait states with the prefetch buffer
(WAITCNT = 0x4317). Many flash and reproduction carts can't run that fast.
Set blindly, the CPU fetches wrong instructions and hangs at once, usually
before the first picture: a white screen. Emulators accept any setting.

Don't set the fast timing blindly. Test it first, from code in IWRAM (a
cart that can't keep up then only returns wrong data, and the test code
can't crash). Checksum the program in ROM at the power-on timing, set the
fast timing, checksum it again a few times, and go back to the safe timing
(0x0003: 4/2 wait states, no prefetch) if anything differs. Give the
player a way to force the safe timing (here: Select held at power-on) for a
cart that passes but still misbehaves, and say so in the README. Keep a
build option that always acts as a failing cart, and check that the game
still plays with it (`-DSMAS_CART_TIMING_TEST_FAIL=ON` here;
`gba/cartbus.iwram.c`).

## 4. Saves

Flash carts and their loaders pick the save type by searching the ROM for
a marker string: `SRAM_V`, `EEPROM_V`, `FLASH_V`, `FLASH512_V` or
`FLASH1M_V`, followed by a version number such as `SRAM_V113`, at a 4-byte
aligned address. With no marker, or the wrong one, saves are lost or the
loader patches the game wrongly. Put exactly one marker in the ROM, for the
type the code actually uses.

SRAM is on an 8-bit bus. Read and write it one byte at a time
(`volatile uint8_t *`), never with 16- or 32-bit accesses, memcpy or DMA.
An emulator may accept wider accesses that real SRAM doesn't. Keep the SRAM
wait setting at 8 cycles (WAITCNT bits 0-1 = 3) for slow carts.

Write saves in small pieces spread over frames, or while nothing time
critical runs; a loader's real-time-save feature may also snapshot SRAM at
any moment, so keep a checksum or a valid flag to detect a half-written
save.

## 5. Memory limits

IWRAM is 32 KB, and its top holds the stacks and the BIOS's own variables
(0x03007FA0-0x03007FFF: the IRQ stack, the interrupt handler pointer, the
BIOS's interrupt flags). Code and data that grow into the stacks corrupt
each other only when the stack is deep, which can be far from start-up and
can differ between an emulator and hardware.

Have the linker script fail the build when IWRAM code, data and bss pass a
set limit, with a margin for the stacks (here an ASSERT in `gba/gba.ld`:
the end of IWRAM's bss stays below 0x03007500, 2.5 KB under the stack top). Build with every compiler version the README allows: the
same source can grow by hundreds of bytes from one version to the next and
pass on one compiler but overflow on another.

## 6. Interrupts

The handler's address goes at 0x03007FFC. A handler must acknowledge each
interrupt by writing its bit to IF (0x04000202) and, for the BIOS's
waiting calls (VBlankIntrWait, IntrWait), also OR it into the BIOS flag
word at 0x03007FF8. Without the second, VBlankIntrWait waits forever on
hardware, while some emulators return anyway.

Flash cart loaders with in-game menus, cheats or real-time saves hook
interrupts or the keypad themselves. If a game works with those features
off but not on, the game's interrupt or start-up code is usually assuming
something the hook changed.

## 7. Video and DMA

VRAM, palette RAM and OAM can't take 8-bit writes: an 8-bit write to
palette RAM or background VRAM writes the byte to both halves of the
halfword, and an 8-bit write to OAM or object VRAM is ignored. Write them
16 or 32 bits at a time.

Change OAM, scrolling and the display registers during VBlank (or in
HBlank, for per-line effects) so the change doesn't land mid-picture.
DMA0 can't read from the cartridge, so ROM-to-RAM copies use DMA3 (or
DMA1/2). Stop a repeating DMA (HBlank effects, sound FIFO) before changing
what it points to.

## 8. Code generation

The ARM7TDMI has no unaligned word or halfword accesses: an unaligned load
reads a rotated value instead of faulting, and emulators copy that
behaviour, so a bad pointer cast can give a wrong value without any crash.
Don't cast byte pointers to wider types unless the address is aligned.

Code that runs from ROM is Thumb (the 16-bit bus); hot code goes in IWRAM
as ARM. Calls between ROM and IWRAM are too far for a plain branch: the
linker needs long-call veneers, and the IWRAM code must be copied there at
start-up before anything calls it.

## 9. Emulators are not hardware

mGBA is close to hardware but starts every game from a clean state and
forgives some things. VBA-M forgives more. Neither emulates a slow flash
cart. Two traps that come up in testing:

A savestate made with an older build restores the old build's RAM into the
new code, which can crash at once and look like a broken build. Test a new
build from a fresh start, never from a savestate. A save file left by an
older build can also hold data the new one doesn't expect; test both with
it and without it.

An emulator set to skip the BIOS starts the game in a slightly different
state from a real power-on. If a BIOS file is available, test with it too.

## 10. Before a release

| Test | Expect |
|---|---|
| Build from a fresh clone with each supported compiler | builds, IWRAM under the limit, the same cartridge where the compiler is the same |
| Check the final file's header (logo, 0x96, complement) | correct |
| mGBA, fresh start, no savestate | boots, plays at full speed |
| VBA-M | boots, plays |
| Emulator with the real BIOS | boots past the logo |
| The forced-failure build | boots, uses the safe timing, plays |
| Select held at power-on | boots, uses the safe timing |
| Save, switch off, load | the save comes back |
| An old save file present | no crash |
| A flash cart in a real GBA, if anyone has one | boots, saves |

When a player reports a problem from hardware, ask for: the GBA model, the
flash cart and its firmware or loader version, whether the loader's extras
(real-time save, cheats, in-game menu, sleep) were on, whether it was a
white screen, a frozen logo or a crash later, and whether holding Select at
power-on changes it.
