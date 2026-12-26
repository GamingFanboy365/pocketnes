# pocketnes
An NES emulator for GBA. My repo is a fork of https://github.com/catskull/pocketnes , which in turn is a mirror of the code taken from the [archive.org](https://web.archive.org/web/20160307074955/http://nes.pocketheaven.com/) mirror, last updated on July 1, 2013. The last version released was 9.98.

Credit to all original authors.

Additions:
    
- Fixed Makefile and linker scripts (.ld) to compile under modern devkitARM using a Docker container (devkitpro/devkitarm).

- Fixed strict C99/C23 pointer errors and inline assembly clobber list errors.

- Rewrote read_rom_header in loadcart.c to safely parse NES 2.0 headers (bypassing the old DiskDude hack) and extract extended ROM sizes and NTSC/PAL/Dendy timing flags.

- Upgraded the Python builder script to dynamically compile multiple .nes ROMs into a single pocketnes.gba multicart payload, automatically generating the dynamic menu and injecting the required 48-byte metadata header for each game.

- Implemented Mapper 30 (UNROM 512): PRG and CHR-RAM banking, with nametable mirroring handled as the header specifies (horizontal, vertical, mapper-switched one-screen, four-screen, and submapper 3's switchable H/V). On self-flashable boards the $8000-$BFFF flash command writes are ignored; flash saving itself isn't emulated. Tested on: Mystic Origins

- Implemented Mapper 38 (Tengen Custom): A highly specialized, single-register Famicom hardware board that hijacks the $7000 SRAM space. Example game: Crime Busters

- Implemented Mapper 41 (Caltron / Myriad): A complex multicart architecture. Fully operational including menu and multi-game selection. Example games: Caltron 6-in-1 and Myriad 6-in-1

- Implemented Mapper 89 (Sunsoft-2 IC02): A proprietary Sunsoft board utilizing a highly packed single-byte register to simultaneously command PRG banking, CHR banking, and single-screen mirroring. Example game: Tetsuwan Atom (Astro Boy)

- Implemented Mapper 113 (HES NTD-8): An expansive unlicensed hardware architecture that intercepts the native Famicom APU/IO memory space ($4100-$5FFF) to orchestrate its bank switching. Example games: Challenge of the Dragon, Mahjong, and Puzzle

- Implemented Mapper 146 (Sachen NINA-06 Alias): It was routed directly into the existing Mapper 79 logic, instantly unlocking compatibility for several specific Asian unlicensed releases. Example games: Galactic Crusader or Silver Eagle

- Implemented Mapper 185 (CNROM Bypass Alias): This board originally featured a physical copy-protection diode that locked out standard emulators. By aliasing it to standard CNROM logic, we completely bypassed the hardware lockout. Example games: Spy vs. Spy, Mighty Bomb Jack, Bird Week, and Seicross

- Implemented Mapper 11 (Color Dreams / Wisdom Tree): A single register architecture that spans the entire upper half of the memory map to command 32KB PRG blocks and 8KB CHR blocks simultaneously. Example games: Spiritual Warfare, Crystal Mines, and Bible Adventures

- Implemented Mapper 225 (various multicarts), including the 4-bit RAM at $5800. Tested on: 110-in-1 (2MB PRG, 1MB CHR); with the CHR ROM support below, the games tested (about 25 menu entries) match Mesen2, apart from one entry that also crashes in Mesen2 and FCEUX.

- Implemented Mapper 28 (Action 53, various current homebrew titles): Tested on Action 53 Volume 4; the menu works and nearly every game plays correctly, including the ones that switch CHR-RAM banks. Known exception: one golf game shows the wrong background colour.

- Fixed Mapper 228 (Action 52 / Cheetahmen II) 16KB/32KB PRG mode selection. With the CHR ROM support below, the Action 52 intro, title screen and menu display correctly, and 17 of the first 18 games tested match the reference emulators. Illuminator shows the right graphics at first but hangs on a black-and-grey screen after its opening transition; it looks like a CPU/NMI timing race rather than a mapper problem.

- Added the stable unofficial 6502 opcodes that were missing (ANC, ALR, ARR, and every addressing mode of LAX, SAX, SLO, RLA, SRE, RRA, DCP and ISC) and fixed the carry flag of AXS. Before, these ran as one-byte NOPs, so the byte after them was executed as an instruction and the game went off the rails. This fixed Star Evil, f-ff and the Dungeon game in Action 53. blargg's instr_test-v5 now passes everything except the unstable opcodes $AB, $9C and $9E.

- Fixed the automatic speed hacks treating loops that only poll $2002 (waiting for the vblank or sprite 0 flag) as idle loops, and loops that read $2007 (which advances the VRAM address). Skipping their iterations could make a game miss the vblank flag and hang, as the 110-in-1 menu sometimes did.

- Added banked CHR-RAM (up to 32KB, four 8KB banks) for mappers 28 and 30. The live bank stays in the emulator's normal 8KB CHR-RAM, and the other banks are kept in otherwise unused GBA VRAM; switching banks swaps them and re-renders the tiles. Savestates only store the live bank.

- Added support for CHR ROM larger than 256KB (up to 2MB), for any mapper. PocketNES stores CHR page numbers in single bytes, so large CHR ROMs now use 8-bit "virtual" page numbers that are assigned on demand and recycled when they run out (src/bigchr.c, src/chrram.s). Savestates hold the real page numbers since 2026-12-26c (below).

- Added playback of direct $4011 writes ("raw PCM"), which games use for digitized voices and drums by writing samples to the DMC's DAC from a timed CPU loop. Before, these were ignored, so the "Lights, camera, Action 52!" intro and similar clips were silent. Each write is queued with its timestamp and played back through the GBA's DirectSound channel at about 21 kHz, about 30ms behind the game (src/dac.s). Playback follows the emulation speed, so when a game's sample loop is more than PocketNES can run at full speed, the clip plays slightly slower and lower rather than breaking up (the Action 52 intro runs at about 98% with the faster wait states below). Matches Mesen2's output for the Action 52 intro.

- PocketNES now sets the cartridge wait states (WAITCNT) to 3/1 with the prefetch buffer on, the setting commercial games use, instead of leaving the power-on default of 4/2 without prefetch. All of the emulator code that runs from ROM gets faster: the Action 52 intro goes from about 90% to about 98% speed, and startup finishes a few frames sooner. SRAM stays at 8 wait states, and the default is restored before resetting to the BIOS or a flash cart menu. Carts that can't be read this fast keep their slower setting: see the next entry.

- Fixed PocketNES not booting on the SuperCard with SuperFW (reported on the forum). The SuperCard's memory is too slow for the 3/1 wait states above; SuperFW patches games in its database so they don't set them, but a PocketNES build isn't in it, so it crashed at boot. Now PocketNES reads part of the ROM at the setting the cart's menu left, then twice at 3/1, and only keeps 3/1 if all three reads agree (src/waitcnt.s; the check is copied onto the stack and run from there, so it doesn't depend on ROM reads and takes no memory of its own). On other carts and emulators nothing changes apart from startup taking 2 frames longer. Not tested on a SuperCard yet.

- Added the standard save-type ID string (SRAM_V113) to the ROM. Flash carts and emulators look for it to decide which save memory a game gets; without it, some carts give no SRAM (so NES game saves and PocketNES settings are lost) or ask you to pick a save type. PocketNES still checks whether the cart has 32KB or 64KB of SRAM.

- Implemented Mapper 37 (Super Mario Bros. + Tetris + Nintendo World Cup, Europe): an MMC3 with an outer bank register at $6000-$7FFF that picks each game's PRG and CHR area; it only takes writes while the MMC3 enables PRG RAM, as on the real board. All three games boot from the menu and match Mesen2. Some dumps of this cart have mapper 4 in their header; builder.py recognises the common one by checksum and packs it as mapper 37 (the .nes file isn't changed).

- Implemented Mapper 82 (Taito X1-017): PRG and CHR banking (including the CHR A12 inversion), mirroring, and the 5KB battery RAM at $6000-$73FF. The chip's IRQ counter isn't emulated (no known game uses it), and neither are the RAM enable registers. Tested on: SD Keiji: Blader, which matches Mesen2 through the title, save file select, name entry and gameplay. Also fixed PocketNES replacing a mapper's own $6000-$7FFF handler with the battery-save handler when the game has a battery, which broke mappers with registers in that range.

- Implemented Mapper 211 (J.Y. Company): the PRG and CHR banking modes, per-nametable mirroring, the multiplier at $5800, and the IRQ counter (PPU A12 mode, run on the MMC3 scanline counter). Tested on: Tiny Toon Adventures 6, whose gameplay and status bar match Mesen2, and Donkey Kong Country 4 (the 2-in-1 with The Jungle Book 2), whose menu, title, world map and first level match Mesen2. Known issue: one scene of its intro uses a ROM nametable (nametable data read from CHR ROM), which isn't emulated, so it shows the wrong graphics for a few seconds. Mapper 209 uses the same chip but isn't enabled yet; mapper 90 is (below).

- Ported fixes from Dwedit's 2025 PocketNES (https://github.com/Dwedit/PocketNES): the Konami VRC3 IRQ counter (mapper 73; Salamander's status bar at the bottom of the screen was missing and now shows), four fixes to the VRC4/VRC6 IRQ timing (mappers 21-25; Akumajou Densetsu, Crisis Force and Wai Wai World 2 look the same before and after, and match Mesen2), the mapper 118 (TxSROM) fix that stops the MMC3 mirroring register overriding the board's own nametable control (Goal! Two matches Mesen2), mapper 218 (Magic Floor, which uses the PPU's nametable RAM as CHR-RAM; its one-screen header was read as four-screen, so it showed a blank screen), and two MMC5 changes: the $A4 nametable layout Castlevania III uses, and a separate CHR bank list for sprites.

- Fixed MMC5 (mapper 5) further. Registers at $5200-$5FFF were decoded by their low byte only, so writes to ExRAM ($5C00-$5FFF) also hit the IRQ and multiplier registers, and ExRAM couldn't be read back at all; ExRAM now works as 1KB of RAM. The multiplier at $5205/$5206 returned the first value squared instead of the product. CHR banking now follows the chip (and Mesen2): with 8x16 sprites, sprites use $5120-$5127 and the background $5128-$512B; with 8x8 sprites, both use the set written last. This works in all four CHR bank sizes and with CHR ROM over 256KB. Metal Slader Glory went from a black screen to playable, with correct portraits and menus; Castlevania III is unchanged. (Extended attributes and PRG RAM were added later; see the next entry.)

- MMC5 extended attribute mode, PRG RAM and nametable mapping, for SimCity. In extended attribute mode ($5104 = 1) every background tile takes its own palette and 4KB CHR bank from ExRAM. PocketNES normally draws backgrounds from one 4KB CHR set at a time, so these tiles are now cached one at a time instead: each (bank, tile) pair gets one of 1024 GBA tiles the first time it is drawn, and the screen is redrawn if the cache fills up. Also added: PRG RAM at $6000-$DFFF through $5113-$5116 (two 8KB chips as on the MMC5 boards; the first is battery-backed NES SRAM, the second uses the 8KB that CHR-ROM games leave free and is included in savestates), the $5102/$5103 RAM write protection, any $5105 nametable layout (including ExRAM written as a nametable), and CPU reads of CHR through $2007 using the CHR registers written last. PRG mode 0 (32KB) used $5115 instead of $5117. SimCity went from scrambled screens to playable: the title, menus, Practice mode, Start New City with its map generator, and bulldozing on the city map match Mesen2 (colours differ slightly because PocketNES's NES palette does), and saving and loading a state in the city works. It runs at about 85-95% of full speed. Not emulated: split screen, fill mode, MMC5 sound, the upper CHR bank bits ($5130) outside extended attribute mode, and 32KB PRG RAM chips (the last two were added later for the Super Mario All-Stars port; see below).

- Implemented Mapper 114 (MMC3 clone with scrambled register addresses, used by SuperGame/Hosenkan pirates): both register layouts (submapper 0 and 1), the scrambled bank-select indexes, the $6000 NROM-style PRG override and the $6001 outer CHR bit, on top of the MMC3 code. Tested on: Super Donkey Kong (Taiwan pirate), which matches Mesen2 from the title through the first level. The first MMC3 revision's IRQ, which Aladdin (Super Game) needs, was added later (below). Mapper 182, an old duplicate number for the same board, isn't enabled. (The 1995 "Lion King" in the ROM pack is a mapper 4 dump and already worked.)

- Fixed Mapper 19 (Namco 129 / 163) and mid-frame background CHR bank switching, plus scaled-display rendering improvements, for Sangokushi II: Haou no Tairiku (霸王的大陆) and its large-CHR hacks:
  - Mapper 19: fixed the 15-bit CPU cycle IRQ counter and timeout scheduling on $5000/$5800 writes, added arbitrary per-nametable CIRAM mapping on $C000-$DFFF (sharing MMC5's m5_ntmapping table), skipped redundant $C000-$DFFF mirroring rebuilds, and fast-forwarded pre-render sprite-0-clear and frame-end busy-wait loops so the strategy map runs at a locked 60 FPS without audio slowdown or single-frame flicker.
  - Mid-frame BG CHR cache reloads and victim cache (src/cart.s): PocketNES only has four 4KB GBA background tile slots, so games that switch more than four BG CHR bank sets in a single frame previously overwrote in-flight slots and drew corrupted tiles. Added a VCOUNT-driven mid-frame reload queue that swaps BG CHR slots after the GBA finishes drawing earlier scanline splits, backed by a 7-page decoded CHR victim cache in unused GBA VRAM to avoid re-decoding 1KB CHR pages from ROM every frame.
  - Scaled display modes (src/cart.s, src/ppu.s, src/loadcart.c, src/timeout.s): added 50/50 hardware alpha-blended BG0/BG1 anti-aliasing, content-aware 8-to-6 row sprite tile scaling for SCALED_SPRITES, and fixed behind-background sprite priority and sprite positioning when scaled.
  - Fixed garbage tiles in Sangokushi II's map after using the PocketNES menu, quicksave (R+Select) or quickload (R+Start). Those use EWRAM that also holds the decoded-tile victim cache above, and the cache wasn't cleared afterwards; now it is, at the point where PocketNES takes that EWRAM back (src/loadcart.c, redecompress).

- The menu now shows this fork's release date ("PocketNES 2026-11-25 on GBA") instead of the 2013 one, so builds can be told apart (suggested on the forum). Change VERSION_NUMBER in src/config.h for each release; the menu line fits 29 characters. Older savestates still load: the loader skips the version text.

- MMC5 additions for the Super Mario All-Stars NES port (the 2024-01 release: NES 2.0 header, 1MB PRG ROM, 1MB CHR ROM, 32KB of battery RAM). It used to show blocks of solid colour and then crawl or hang after the file select. The upper CHR bank bits ($5130) now work in every mode, not only with extended attributes: each CHR bank register keeps the two bits $5130 held when it was written, as on the chip, so all 1MB of CHR can be reached. Code can now run from ExRAM ($5C00-$5FFF), where the port copies its bank-switching routines. The first PRG RAM chip can now be 32KB (banks 0-3) when an NES 2.0 header asks for more than 8KB: bank 0 is NES SRAM as before, and banks 1-3 are 24KB of EWRAM below the ROM bank tables (taken from the ROM cache, only for such games). Savestates include banks 1-3 (a new "SRMX" block; older savestates still load). The game keeps its save files ("SAVE & CONTINUE") in bank 1, so banks 1-3 also have a battery save of their own: a separate block in GBA SRAM, written about half a second after the game last changed them, when the PocketNES menu opens before that, and after a savestate loads (its banks then become the saved ones, as NES SRAM does). Erasing the game's SRAM in the menu erases that block too. The block keeps 128 bytes of room to grow, so a save normally rewrites only the block, which stops the game for about 3 frames; creating it (the first time the game runs) or growing it rewrites all of GBA SRAM, which takes about a quarter of a second with 32KB SRAM and longer with 64KB. All four games (Super Mario Bros., The Lost Levels, Super Mario Bros. 2 and Super Mario Bros. 3) start, play at full speed and look the same as in Mesen2, and a game saved with SAVE & CONTINUE is still there after switching off and on, as in Mesen2. Not emulated: MMC5 sound (in testing, the port only used its PCM channel in the title demo).

- Fixed 6502 code that runs on from one 8KB bank into the next when the two aren't next to each other in GBA memory. PocketNES keeps the 6502 program counter as a pointer into the bank it is in, so such code carried on in whatever came next (after NES SRAM, PocketNES's own code). Programs written for the Disk System's 32KB of RAM at $6000-$DFFF do this:
  - Super Mario All-Stars NES port: The Lost Levels' jump code runs on from $7FFF into $8000 and branches from $7FF9 to $800C, so a jump at running speed made Mario sink through the floor and lose a life. NES SRAM is now followed by 32 bytes of opcode $02 (an invalid opcode), and reaching them carries on at the real $8000-$801F.
  - Mapper 40 (NTDEC 2722, the cartridge conversion of The Lost Levels) didn't get past the title: its code also runs on from $BFFF into the switchable bank at $C000, and its IRQ (4096 CPU cycles after a write to $A000-$BFFF, for the status bar) wasn't emulated at all. ROM bank 6 is now copied into NES SRAM (which the board doesn't have) and runs from there, $8000-$DFFF runs from a 24KB copy of banks 4, 5 and the selected $C000 bank (copied again when the game selects another, about once per world), and the IRQ is emulated. It starts and plays as in Mesen2, savestates included.
  - Not covered: a branch more than 32 bytes past $8000, an instruction whose operand bytes cross $8000, and code at $6000 in RAM banks other than NES SRAM.

- Fixed a freeze in the Super Mario All-Stars NES port after a savestate was saved (reported on the forum for The Lost Levels: the game stopped on a black screen after a level was beaten, just before the screen with the next level's number, and sometimes right after saving a state). Saving a savestate runs the same clean-up as loading one, and MMC5's part of it took the $6000-$7FFF write handler to be the default one again. In the middle of a game it is MMC5's own, so that got recorded as the handler to pass battery RAM writes on to: the next write to the first 8KB of battery RAM, which is where the game keeps its save files, called itself for ever. It now keeps the handler it recorded the first time, and sets $6000-$7FFF back to the default before mapping what $5113 selects (a savestate loaded in the middle of a game could otherwise leave the bank from before the load in place). Loading a savestate straight after starting the game was not affected, which is why reloading got past the freeze.

- Mapper 9 (MMC2, Mike Tyson's Punch-Out!! and Punch-Out!!) and mapper 10 (MMC4, Fire Emblem, Famicom Wars) now draw their graphics properly (asked about on the forum). These chips give each half of the tile memory two 4KB banks and switch between them when the picture reaches tile $FD or $FE, so Punch-Out!! changes tile sets part way along a line of the screen. PocketNES only ever had a stub for this, so every Punch-Out!! screen was garbled. Now both banks are in GBA video memory at once and each background tile is pointed at the right one, worked out once a frame from the nametables and the horizontal scroll, the way the NES fetches them; sprites get the bank the latch picks for each 8-line band, from the sprites in OAM with tiles $FD/$FE. Tested against Mesen2: the attract screens, the Mike Tyson intro (scrolled sideways, with the big green name in sprites), the title, the fight card and a fight match, and savestates saved and loaded mid-fight work. Not emulated: a switch part way down an 8-pixel tile row (the first line of the row uses the bank of the other seven) and different horizontal scrolls in one frame. Mapper 10 has the same code but no mapper 10 game was tested.

- Fixed a crash in the middle of play that the $4011 sample playback could cause (reported on the forum for The Lost Levels after a while of play, mostly from World 2 on; reproduced in World 3-2 of the mapper 40 version and in 1-2 of the All-Stars port). When the queue of $4011 writes ran empty, the refill marked the next write as far in the future, but tested whether a write was due with a signed compare that overflows for a quarter of the time the playback clock takes to wrap around. In that window the refill read on past the end of the queue for ever, and each sound timer interrupt started another refill on top of it until the stack ran into the emulator's variables and the GBA jumped to garbage. A savestate made after that point kept the damaged state. The refill now tests the sign of the difference, which works across the wrap, and the sound timer interrupt is masked while its own handler runs, so a refill that ever runs long can't stack up. Neither change takes any more IWRAM.

- Fixed games without CHR ROM (their graphics are in CHR-RAM) crashing at boot or showing garbage since the Sangokushi II update (PR 14, 2026-11-25): Castlevania no longer booted (reported on the forum by AaronZ), and Life Force, the 240p Test Suite and others broke the same way. When the scaling mode or the NES sprite size changed, PocketNES marked all 512 tiles to be drawn again but wrote 32 bytes too many, which removed the marker that ends the tile update loop, so the loop ran on through other memory (src/ppu.s, check_spr_scale_mode). Castlevania and Life Force, which use the same kind of cartridge, both play correctly again.

- Fixed the background turning to garbage after loading a savestate in games without CHR ROM, also since PR 14: the two pattern tables could end up in each other's place (src/cart.s, loadcart_asm).

- New display setting, "Picture" (menu, Display Settings), for games whose status bar is cut off at the top, such as the Castlevania games (reported by AaronZ). The scaled display modes show 213 of the NES's 240 lines and leave out the top 16; "4", "8" or "12 lines lower" shows that much more of the top and leaves out the same amount at the bottom. It is saved with the other settings. It takes the place of the old "Scaling: Flicker" line, which no longer did anything. The 8 pixels cut off at the left and right are the same as before: the NES picture is 256 pixels wide and the GBA's screen is 240 (src/ui.c, src/io.s, src/ppu.s, src/cart.s).

- Fixed settings changed in the first session on an empty save not being kept. The compiler assumed that a pointer passed as another type isn't changed by the call, so PocketNES noted a wrong address for its settings and never wrote the new ones; the build now uses -fno-strict-aliasing.

- Went through a checklist for real GBA hardware, docs/GBA-HARDWARE-CHECKLIST.md (its "this port" notes and file names are about another project). Changed for PocketNES:
  - Start-up now stops all DMA, timers and interrupts that a flash cart's menu may have left running, before it sets up memory (src/gba_crt0_my.s). In a test that starts PocketNES with those running and memory full of junk, the last version crashed and this one plays.
  - Hold Select while PocketNES starts to use the slowest cartridge timing, for a flash cart that still misbehaves with the automatic check (src/waitcnt.s).
  - The build stops if IWRAM leaves less than 384 bytes for the stack (src/gba_cart_my.ld).
  - builder.py pads each game to a multiple of 16 bytes, because the GBA can't read unaligned words.

- Implemented Mapper 90 (J.Y. Company, the same chip as mapper 211 with ordinary nametables), which showed a black screen before. Tested on: Aladdin (Hummer Team), Super Mario World (first castle) and Mortal Kombat II Special (two rounds of a fight), all with working savestates. What mapper 211 doesn't emulate is missing here too (src/Mappers/map211.s).

- Fixed Aladdin (Super Game, mapper 114) hanging on a gray screen after the title. It relies on the first MMC3 revision, where a timer value of 0 gives one interrupt instead of one on every line. It now plays, and savestates work (src/Mappers/map114.s, map4.s).

- Fixed savestates that stopped working after an update or a restart:
  - The Lost Levels (mapper 40): a savestate held an address inside PocketNES, so loading it in another version crashed or reset the game. States made since 2026-11-25 are converted when they load (src/timeout.s).
  - Games with more than 256KB of CHR ROM, such as 110-in-1, came back with the wrong graphics after loading a state. Ones saved by older versions can still look wrong until the game switches its graphics (src/bigchr.c).

- Fixed wrong tiles in games with more than 256KB of CHR ROM since the Sangokushi II update (PR 14): when PocketNES reused a page number, it cleared only 7 of the 32 entries of its cache of decoded tiles. In Mortal Kombat II Special the health bars were drawn with pieces of the fighters (src/bigchr.c).

- MMC3 (mapper 4 and its relatives): the scanline counter starts again after a counter value of 0, follows pattern table changes in $2000 during the frame, and is clocked by $2006 writes with the screen off. In these cases interrupts could stay away, and split screens with them (src/Mappers/map4.s, src/ppu.s).

- Sound, checked with the public APU test ROMs: a repeated fading note starts at full volume at once instead of staying nearly silent for up to 62 ms; one-byte DMC samples raise their interrupt or loop; the frame interrupt, the frame counter's start and its PAL steps, and $4015 reads have the NES's timing (src/sound.s).

- CPU, checked with the public CPU test ROMs: added the unstable unofficial opcodes ($8B, $93, $9B, $9C, $9E, $9F, $AB, $BB), which ran as one-byte NOPs so that their operands ran as code; the automatic speed hacks no longer skip a wait loop that an interrupt has just ended; one more instruction runs between CLI or PLP and a waiting interrupt; the status register is $34 at power-on (src/6502.s, src/speedhack_asm.s, src/new_speed_hack.c).

- Graphics: the scaled display modes choose the lines they blend from the right setting again. Since PR 14 they read it from the $4011 sample queue, and L+Select did nothing. Also fixed: the sprite address ($2003) is only reset by drawing, not at every vblank; $3000-$3EFF mirrors the nametables correctly; and sprite DMA works from the RAM mirrors at $0800-$1FFF. Buffers from PR 14 that could overwrite part of a large compressed game have memory of their own (src/ppu.s, src/cart.s).

To-do: mappers not implemented yet. Board names and example games come from each mapper's page on the NESdev wiki.

| Mapper | Board / chip | Example games | Notes |
|---|---|---|---|
| 13 | NES-CPROM | Videomation | the only known game |
| 31 | homebrew CPLD board (InfiniteNESLives Mapper 31, EverDrive N8) | 2A03 Puritans, Famicompo Pico, RNDM, EZNSF | mostly homebrew music (NSF) carts |
| 44 | MMC3-based multicart | Super Big 7-in-1 | |
| 45 | GA23C ASIC (MMC3-based multicart) | Super New Year Cart 15-in-1 (超强年度新卡) | |
| 46 | Rumble Station (Color Dreams multicart) | Rumblestation 15-in-1 | |
| 47 | MMC3-based multicart | Super Spike V'Ball + Nintendo World Cup | |
| 48 | Taito TC0690 | Don Doko Don 2, Bubble Bobble 2 (J), Captain Saver (J), The Jetsons: Cogswell's Caper! (J), Bakushou!! Jinsei Gekijou 3 | many dumps are mislabelled as mapper 33 |
| 49 | MMC3-based multicart | Super HIK 4-in-1 | |
| 52 | Realtec 8213 and similar MMC3-based multicarts | Mario Party 7-in-1, Well 8-in-1 (AB-128) | |
| 57 | NROM/CNROM-style multicart | GK 47-in-1, 6-in-1 (SuperGK) | |
| 58 | NROM/CNROM-based multicarts | 21-in-1 (AS-5321), 50-in-1 (WQ1806 B), 55-in-1 (WQ2006 B), 68-in-1 (HKX5268) | mapper 213 is a duplicate |
| 61 | GS-2017, NTDEC 0324, NTDEC BS-N032 | Tetris Family 9-in-1, HQ 15-in-1, 32-in-1 | |
| 62 | multicart | Super 700-in-1 | |
| 83 | Cony/Yoko ASIC | Street Fighter II Pro, Fatal Fury 2, World Heroes 2, Mortal Kombat II/V Pro | |
| 91 | JY830623C, YY840238C, EJ-006-1 | Street Fighter 3, Mortal Kombat II, Dragon Ball Z 2, Mario & Sonic 2 | |
| 95 | NAMCOT-3425 | Dragon Buster (J) | |
| 96 | discrete logic | Oeka Kids: Anpanman no Hiragana Daisuki, Oeka Kids: Anpanman to Oekaki Shiyou!! | needs the Oeka Kids drawing tablet |
| 121 | Kǎshèng A9711/A9713 (protected MMC3 clone) | Sonic & Knuckles 5, Sonic 3D Blast 6, Street Fighter Zero 2 '97, Super Real Bout 97 | |
| 125 | UNL-LH32 | Monty no Doki Doki Daisassou (Monty on the Run) | a Famicom Disk System game converted to cartridge |
| 153 | Bandai FCG board, LZ93D50 with 8KB battery WRAM | Famicom Jump II: Saikyou no 7-nin | the only game |
| 154 | NAMCOT-3453 | Devil Man | mapper 88 plus a nametable control bit |
| 155 | MMC1A (2ME board) | two games rely on MMC1A behaviour (not named on the wiki) | like mapper 1, but PRG RAM is always enabled |
| 157 | Bandai Datach Joint ROM System | Battle Rush, Crayon Shin-chan: Ora to Poi Poi, Dragon Ball Z: Gekitou Tenkaichi Budoukai, J-League Super Top Players, SD Gundam Wars | Datach barcode reader games |
| 159 | Bandai FCG board, LZ93D50 with 128-byte EEPROM | Dragon Ball Z: Kyoushuu! Saiya-jin, Magical Taruruuto-kun: Fantastic World!!, SD Gundam Gaiden: Knight Gundam Monogatari | |
| 188 | Bandai M60001 | Karaoke Studio | needs the cartridge's microphone |
| 189 | TXC PT8154/PT8159 MMC3 clones | Thunder Warrior, Street Fighter II: The World Warrior (pirate), Master Fighter II | |
| 200 | MG109 | 1993 Super 50-in-1 | |
| 201 | BNROM/CNROM-style multicart | 8-in-1, 21-in-1 (2006-CA) | |
| 202 | 150-in-1 pirate cart | none named | |
| 203 | multicart | 35-in-1 (Duck Hunt, Hogan's Alley, Wild Gunman, Battle City) | |
| 207 | Taito X1-005 variant | Fudou Myouou Den | a modified mapper 80 board |
| 209 | J.Y. Company ASIC | Mighty Morphin' Power Rangers III, Mike Tyson's Punch-Out!! (pirate), Shin Samurai Spirits 2 | same chip as mapper 211, plus a CHR latch |
| 210 | Namco 175 / Namco 340 | Famista '91, Famista '92, Family Circuit '91, Chibi Maruko-chan: Uki Uki Shopping, Dream Master | many dumps are set to mapper 19 |
| 212 | discrete-logic multicart ("BMC Super HiK 300-in-1") | none named | |
| 213 | multicart | 9999999-in-1, 168-in-1 | duplicate of mapper 58 |
| 226 | discrete logic | 76-in-1, Super 42-in-1, 63-in-1 | |
| 227 | 810449-C-A1, FW-01, N120-72 | 1992 Contra 120-in-1 | |
| 229 | BMC 31-in-1 | none named | |
| 231 | multicart | 20-in-1 | |
| 233 | multicart | an "Unknown Multi Cart 1" (Galaxian, 10 Yard Fight, Balloon Fight, ...) | the wiki says that dump may be bad |
| 234 | Maxi 15 (CNROM and NINA-03 combination) | Maxi 15 multicart | |
| 242 | ET-113 variant (UNL-43272) | Waixing's Chinese RPGs (none named) | |
| 268 | AA6023 ASIC (COOLBOY, MINDKIDS and other boards) | 218-in-1 Real Game, MegaMan 8-in-1, Data East All-Star Collection, PocketGames 150-in-1 | NES 2.0 only; up to 32MB of PRG ROM |
| 256 and up | other NES 2.0-only boards | most newer pirate and multicart boards | |

The Famicom Disk System (mapper 20) isn't supported either; it's a disk drive add-on rather than a cartridge board.

To compile pocketnes.gba:

sudo docker run --rm -v "$PWD":/src -w /src devkitpro/devkitarm make

Please note I am using AI to help me code this, so I'm not a coder in the traditional sense.
