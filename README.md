# PocketNES

PocketNES is an NES emulator for the Game Boy Advance. This is a fork of [catskull/pocketnes](https://github.com/catskull/pocketnes), a mirror of the source of the last official release, 9.98 (July 1, 2013, from the [archived PocketNES site](https://web.archive.org/web/20160307074955/http://nes.pocketheaven.com/)). It adds more games, more accurate emulation and a build that works with today's tools.

All credit for PocketNES goes to its original authors. Some fixes come from [Dwedit's 2025 PocketNES](https://github.com/Dwedit/PocketNES).

I'm using AI to help me code this, so I'm not a coder in the traditional sense.

## Adding your games

`pocketnes.gba` is the emulator on its own, without games. To add yours, put your `.nes` files next to it and run (Python 3 is needed):

    python3 builder.py game1.nes game2.nes

This makes `play_me.gba`, which you can copy to a flash cart or open in a GBA emulator. With more than one game, it starts with a menu. The menu shows the first 31 characters of each file name. No NES games are included here.

## Controls

| Buttons | What they do |
|---|---|
| L + R | Open the menu: display settings, savestates, battery saves, cheats, autofire |
| R + Select | Quick save |
| R + Start | Quick load |
| L + Start | Switch between normal speed, no speed limit and slow motion |
| L + Select | Change how lines are blended in the scaled display modes |
| L or R | Scroll the picture up and down in the unscaled display mode |
| Hold Select while starting | Use the slowest cartridge timing, for a flash cart that misbehaves |

If a status bar is cut off at the top, open the menu and choose Display, then Picture, to move the picture 4, 8 or 12 lines lower. If text is cut off at the left, change Sideways to move the picture 4 or 8 pixels right. The same amount is then lost on the other side.

## Additions

The full technical notes are in [docs/CHANGELOG.md](docs/CHANGELOG.md).

### Latest version: 2026-12-26e

- Sprites line up with the background in the default display mode. They were drawn a line too high, and big ones could come out uneven, such as the item box in *Castlevania*.
- New "Sideways" setting, for games whose text is cut off at the left.

From 2026-12-26 to 2026-12-26d:

- *Mike Tyson's Punch-Out!!*: the scoreboard, crowd and ropes no longer turn to junk in the demo fight, or after changing the Display setting during a fight.
- Games without CHR ROM, such as *Castlevania* and *Life Force*, work again. They had been broken since 2026-11-25.
- New games: *Aladdin* (both the Hummer Team and Super Game versions), the pirate *Super Mario World* and *Mortal Kombat II Special*.
- More accurate CPU, sound, graphics and MMC3 timing, checked with public test ROMs.
- Savestates keep working after an update to *The Lost Levels*, and in games with more than 256KB of graphics.
- New "Picture" setting, and safer start-up on flash carts.

### Mappers

A mapper is the type of chip or board inside an NES cartridge. This fork adds or repairs these:

| Mapper | Board / chip | Tested with, or example games |
|---|---|---|
| 5 | MMC5 | *Castlevania III*, *SimCity*, *Metal Slader Glory*, *Super Mario All-Stars* NES port |
| 9 | MMC2 | *Mike Tyson's Punch-Out!!* |
| 10 | MMC4 | *Fire Emblem*, *Famicom Wars* (not tested) |
| 11 | Color Dreams / Wisdom Tree | *Spiritual Warfare*, *Crystal Mines*, *Bible Adventures* |
| 19 | Namco 129 / 163 | *Sangokushi II: Haou no Tairiku* |
| 21-25, 73 | Konami VRC2, VRC3, VRC4 and VRC6 timing | *Salamander*, *Akumajou Densetsu*, *Crisis Force* |
| 28 | Action 53 | *Action 53* Volume 4 |
| 30 | UNROM 512 | *Mystic Origins* |
| 37 | MMC3 multicart | *Super Mario Bros. + Tetris + Nintendo World Cup* |
| 38 | Bit Corp. board | *Crime Busters* |
| 40 | NTDEC 2722 | *The Lost Levels* (cartridge conversion) |
| 41 | Caltron / Myriad | *Caltron 6-in-1*, *Myriad 6-in-1* |
| 82 | Taito X1-017 | *SD Keiji: Blader* |
| 89 | Sunsoft-2 | *Tetsuwan Atom* |
| 90, 211 | J.Y. Company | *Aladdin*, *Super Mario World*, *Tiny Toon Adventures 6*, *Donkey Kong Country 4* |
| 113 | HES NTD-8 | *Challenge of the Dragon*, *Mahjong*, *Puzzle* |
| 114 | MMC3 clone | *Aladdin* (Super Game), *Super Donkey Kong* |
| 118 | TxSROM | *Goal! Two* |
| 146 | Sachen (same as mapper 79) | *Galactic Crusader*, *Silver Eagle* |
| 185 | CNROM with copy protection | *Spy vs. Spy*, *Mighty Bomb Jack*, *Bird Week*, *Seicross* |
| 218 | Magic Floor | *Magic Floor* |
| 225 | Multicart | *110-in-1* |
| 228 | Action 52 | *Action 52*, *Cheetahmen II* |

These mapper numbers are supported in total: 0, 1, 2, 3, 4, 5, 7, 9, 10, 11, 15, 16, 17, 18, 19, 21, 22, 23, 24, 25, 26, 28, 30, 32, 33, 34, 37, 38, 40, 41, 42, 64, 65, 66, 67, 68, 69, 70, 71, 72, 73, 74, 75, 76, 77, 78, 79, 80, 82, 85, 86, 87, 88, 89, 90, 92, 93, 94, 97, 99, 105, 113, 114, 118, 119, 140, 146, 151, 152, 158, 163, 178, 180, 184, 185, 187, 206, 211, 218, 225, 228, 232, 245, 249, 252, 254.

### Emulation

- **ROM formats:** NES 2.0 headers, CHR ROM up to 2MB, and up to 32KB of banked CHR-RAM.
- **CPU:** all the unofficial instructions work, and the automatic speed hacks no longer skip loops a game depends on.
- **Sound:** digitized voices and drums written straight to the sound chip ($4011) now play. Note fades and sound timing are closer to a real NES.
- **Graphics:** games can switch background graphics many times in a frame, and the scaled display modes are smoother.
- **Speed:** faster cartridge timing on carts that can take it. Slower ones, such as the SuperCard, are detected at start-up.

### Saves

- Flash carts and emulators can now detect the save type (SRAM).
- Savestates are meant to keep working from one version to the next.
- Settings changed the first time you play are kept.

## Known limitations

- Testing is done in the mGBA emulator, with [Mesen2](https://github.com/SourMesen/Mesen2) as the reference. Reports from real hardware are welcome.
- The NES picture is 256 pixels wide and the GBA screen is 240, so 16 pixels are always cut off: 8 at each side, or more on the right with the Sideways setting.
- *SimCity* runs at about 85-95% of full speed.
- MMC5's extra sound channels, split screen and fill mode aren't emulated.
- Mapper 30 flash saving isn't emulated.
- *Donkey Kong Country 4* shows the wrong graphics for a few seconds in its intro.
- When last checked, *Illuminator* in *Action 52* hung after its opening, and a golf game in *Action 53* Volume 4 had the wrong background colour.
- Savestates of *110-in-1* and similar games made before 2026-12-26c can look wrong until the game changes screens.
- Famicom Disk System games (mapper 20) aren't supported, because the system is a disk drive and not a cartridge.

## Building PocketNES

You need Docker. This makes `pocketnes.gba`:

    sudo docker run --rm -v "$PWD":/src -w /src devkitpro/devkitarm make

Before a release, go through [docs/GBA-HARDWARE-CHECKLIST.md](docs/GBA-HARDWARE-CHECKLIST.md).

## To do: mappers not supported yet

Board names and example games come from each mapper's page on the NESdev wiki.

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
