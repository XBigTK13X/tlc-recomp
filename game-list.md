# The Learning Company Port & Tablet UX Matrix

## Reader Rabbit

### Reader Rabbit 1 (`./Reader Rabbit/RR 1`)
- **Port:** Ported, not yet played through.
- **Pack:** about 12 MB.
- **Pipeline Reuse:** Tier 1 (~85–95% reuse). Baseline `PMAP`/`ASEQ`/`RRGB`/`NFNT`/`WAVE` engine with `246..255` static palette patching.
- **Tablet UX:** Great. 100% point-and-click hub and drag-and-drop/tile mini-games; typing only needed at initial player sign-in.

### Reader Rabbit 2 (`./Reader Rabbit/RR 2`)
- **Port:** Ported, not yet played through. Match and Dance are not yet checked against their specs.
- **Pack:** about 33 MB.
- **Pipeline Reuse:** Tier 1. The RR1 `ASEQ`/`PMAP`/`RRGB`/`SND`/`NFNT` readers parse RR2 unchanged at the same 512x384 size, and the `RR2_256`, `RR2_SND`, and `POPUP` containers are byte-identical to RR1's. New readers are needed for the data types `SSTR`, `STRN`, `WMGW`, `WMBW`, and `WMLF`; `LIPS` is present but never loaded, `FONT.DAT` adds `TEXT`, and the title sounds are bare `RIFF` without the TLC sound header. The structure is a main menu with four activities.
- **Tablet UX:** Great. Taps cover navigation and activities with no dragging, and sign-in has on-screen letter keys. The last Word Mine level needs typed letters, Backspace, and Enter, which uses the system keyboard. Activities have no on-screen leave control of their own, so stepping back one screen relies on Escape or Android back. The portal's Games button leaves the game from anywhere.

### Reader Rabbit 3 (`./Reader Rabbit/RR 3`)
- **Port:** Ported, not yet played through.
- **Pack:** about 43 MB.
- **Pipeline Reuse:** Tier 2. A different engine generation from RR1 and RR2 (an object-oriented runtime with its own framework, at the same 512x384 size) that shares no resource format with them: no `ASEQ`, `PMAP`, `SND`, or `NFNT`. New readers are needed for `GGGG` graphics, `RRGB` palettes in a new layout, `TTTT` text, `FFFF` phrase lists, `FNT_` fonts, `WAVX` clips, and `SNDB` clip lists, plus a resource directory embedded in the EXE. Music is General MIDI, rendered at build time with `fluidsynth`. The structure is a main menu with four story activities and a newspaper screen that prints their stories. The shared Godot runtime, pack format, and portal shell are reused.
- **Tablet UX:** Great. Taps cover navigation and activities; the only drag is an optional scroll bar thumb. Sign-in and the typed phrase choice in Ed Words use the system keyboard. Retail printing and text export become a page image and a text file saved in the profile's save directory, which most Android users cannot reach.

### Reader Rabbit Kindergarten (`./Reader Rabbit/RR K`)
- **Port:** Ported, not yet played through. The entrances of paths 2 to 5 are not yet checked against their specs.
- **Pack:** about 81 MB.
- **Pipeline Reuse:** Tier 2. The Typhoon edition is a different engine generation from RR1 and RR2: resources live in OLE compound-file libraries (`.trl`, read with `olefile`) split across `TYPHOON/` and `LIBS/`, with new graphics, animation, text, and sound readers. The display is 640x480. The `surf.smk` intro movie is transcoded at build time to Ogg Theora with `ffmpeg`, and the serif font comes from a user-supplied TrueType file. The structure is a camp hub with five story paths of activities and a closing party. Speech recognition is dropped; every activity has a click path.
- **Tablet UX:** Great. Play is taps plus drag and paint input, with no typing. Retail printing becomes a page preview and a PNG saved in the profile's save directory, which most Android users cannot reach.

### Reader Rabbit 1st Grade (`./Reader Rabbit/RR 1st`)
- **Port:** Ported, not yet played through.
- **Pack:** about 160 MB.
- **Pipeline Reuse:** Tier 2. A Borland C++ engine that shares no resource format with RR1, RR2, or RR3 (no `PMAP` or `ASEQ`): resources live in two `.DF` containers with numeric ids, with new picture, animation, sound, font, cursor, and text readers. The display is 640x480. The 35 Smacker movies are transcoded at build time to Ogg Theora with `ffmpeg`. Input is the disc root or a disc image. The structure is a hub with four places of activities, a clock that tracks progress, and a finale. The shared Godot runtime, pack format, movie transcode, and portal shell are reused.
- **Tablet UX:** Great. Play is taps and dragging, and sign-in has on-screen letter buttons, so no system keyboard is needed. Paintings are kept in the player's profile and reopened in the game.

### Reader Rabbit 2nd Grade (`./Reader Rabbit/RR 2nd`)
- **Port:** Ported, not yet played through. The journal, e-mail, and shell screens are not yet checked against their specs.
- **Pack:** about 94 MB.
- **Pipeline Reuse:** Tier 2. Borland C++ `OM++` engine with NE resource files (`ASEQ`, `COMB`, `RRGB`, `LIPS`, `TEXT`, `NFNT`, `WAVE`); no `PMAP`. 640x480, six Smacker movies transcoded at build time.
- **Tablet UX:** Good. Point-and-click screens and drag or tap pieces in e-mail; walking, jumping, and steering use held arrow keys and Space, so they need on-screen buttons; typed names and a typed journal story need the on-screen keyboard. Printing saves a PNG; voice recording is not ported.

---

## Super Seekers

### Treasure Mountain (`./Super Seekers/01 - (1990) Treasure Mountain`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse). 16-bit DOS `MZ`/`NE` segmented executable with EGA planar/VGA sprites and AdLib/OPL2 audio.
- **Tablet UX:** Hybrid. Riddle prompts work well with touch, but walking, climbing ladders, and net-catching elves require a virtual D-pad and action button.

### Treasure Mountain v2 (`./Super Seekers/01 - (1990) Treasure Mountain v2`)
- **Pipeline Reuse:** Tier 1 (~85–95% reuse). Windows CD release built on the `PMAP`/`ASEQ`/`RRGB`/`WAVE` engine.
- **Tablet UX:** Hybrid. Clickable riddle UI and on-screen controls translate well, paired with a virtual D-pad or tap-to-walk for mountain traversal.

### Treasure MathStorm (`./Super Seekers/02 - (1992) Treasure MathStorm`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse). 16-bit DOS segmented binary requiring far-pointer data extraction and DOS graphics/audio unpackers.
- **Tablet UX:** Hybrid. Math prompts work via touch, while ladder climbing, snowball throwing, and net catching need a virtual D-pad and action buttons.

### Treasure MathStorm v2 (`./Super Seekers/02 - (1992) Treasure MathStorm v2`)
- **Pipeline Reuse:** Tier 1 (~85–95% reuse). Windows CD release reusing the `PMAP`/`ASEQ`/`RRGB` runtime and `.data` collision/layout tables.
- **Tablet UX:** Hybrid. Includes mouse-clickable number pads for math puzzles; needs a virtual D-pad/buttons for snow-mountain platforming.

### Treasure Cove (`./Super Seekers/03 - (1992) Treasure Cove`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse) for DOS; Tier 1 (~85–95% reuse) if Windows CD `PMAP`/`ASEQ` edition.
- **Tablet UX:** Hybrid. Clues and gem selection are touch-friendly; underwater swimming and flashlight/net actions need virtual directional and action buttons.

### Treasure Galaxy (`./Super Seekers/04 - (1994) Treasure Galaxy`)
- **Pipeline Reuse:** Tier 1 (~85–95% reuse). 1994 Windows `PMAP`/`ASEQ`/`RRGB` release closely matching *Reader Rabbit 1 Deluxe*.
- **Tablet UX:** Hybrid. Clickable math/logic puzzles and star-map UI translate cleanly; space-scooter movement needs a virtual stick/D-pad.

---

## Super Solvers

### Midnight Rescue (`./Super Solvers/01 - Midnight Rescue`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse). Early 16-bit DOS executable with EGA graphics, OPL2 sound, and segmented memory addressing.
- **Tablet UX:** Poor direct fit. Built around DOS keyboard controls (arrow keys, Spacebar, Enter) for timed hallway platforming and camera-snapping robots; requires a full virtual controller and touch-clickable HUD buttons.

### OutNumbered (`./Super Solvers/02 - OutNumbered`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse). Early 16-bit DOS `MZ` binary requiring custom sprite/sound unpackers and segmented table extraction.
- **Tablet UX:** Poor direct fit. Keyboard-driven movement, jumping, and zapper firing mixed with timed math keypad entry; requires a full virtual gamepad plus an on-screen number pad.

### Challenge of the Ancient Empires (`./Super Solvers/03 - Challenge of the Ancient Empires`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse). 16-bit DOS platformer/puzzler with custom tile maps and EGA/VGA asset formats.
- **Tablet UX:** Poor direct fit. Relies on precise keyboard platforming, climbing, and light-beam/switch hotkeys; needs a full virtual gamepad overlay.

### Spellbound (`./Super Solvers/04 - Spellbound`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse) for DOS; Tier 1 (~85–95% reuse) if Windows CD `PMAP`/`ASEQ` edition.
- **Tablet UX:** Poor direct fit. Core gameplay centers on typing words and filling in spelling puzzles via physical keyboard; requires a custom docked QWERTY or letter-tile keyboard that does not cover the 4:3 playfield.

### Mission THINK (`./Super Solvers/05 - Mission THINK`)
- **Pipeline Reuse:** Tier 2 (~45–60% reuse). Late-90s 32-bit Windows PE binary; Ghidra PE decompilation and `SpeechQueue` transfer directly, while custom 16-bit color sprite/archive unpackers are new.
- **Tablet UX:** Great. Turn-based grid strategy and logic puzzles controlled 100% by clicking tiles and pieces with zero typing or reflex timing.

### Gizmos and Gadgets (`./Super Solvers/06 - Gizmos and Gadgets`)
- **Pipeline Reuse:** Tier 3 (~25–35% reuse) for DOS; Tier 1 (~85–95% reuse) if Windows CD `PMAP`/`ASEQ` edition.
- **Tablet UX:** Hybrid. Gear, circuit, magnet, balance, and vehicle assembly puzzles are 100% mouse drag-and-drop and feel native on touch; warehouse platforming, blimp flight, and races need a virtual stick/buttons.

---

## ClueFinders

### ClueFinders Series (`./Clue Finders`)
- **Pipeline Reuse:** Tier 2 (~45–60% reuse). 32-bit Windows PE executables compatible with `GhidraExport.java`, `split_decomp.py`, `dump_data_tables.py`, and `audit.py`; requires new `.MHK`/`.DAT` archive unpackers, 16-bit RLE sprite decoding, Smacker (`.SMK`) video conversion, and a `640x480` room runtime.
- **Tablet UX:** Great. Pure point-and-click adventure, clickable inventory, and self-contained logic/math puzzle screens map 1:1 to touch taps without needing virtual buttons or a keyboard.