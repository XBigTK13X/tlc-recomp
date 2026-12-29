# The Learning Company Portal

This project ports Learning Company games that do not run well under Wine, DOSBox, and similar layers to modern platforms. The result is one Godot 4.7 portal that ships as a Linux binary and an Android APK, with a launcher for every game you own.

Six Reader Rabbit games are ported: 1, 2, 3, Kindergarten, 1st Grade, and 2nd Grade. No missing screen is known, but none of the games has been played through from start to finish. Some parts have not yet been compared line by line with their behavior specs:
- Reader Rabbit 2: Match and Dance.
- Reader Rabbit's Kindergarten: the entrances of paths 2 to 5.
- Reader Rabbit's 2nd Grade: the journal, e-mail, and the sign-in, world map, progress, and options screens.

No copyrighted material is provided. The games are reimplemented as readable GDScript, and their art, sound, and data are extracted at build time from your own retail copies.

## Building From Your Own Retail Copies

### 1. Place the retail files
Put each retail copy under `airef/games/<folder>/`. `airef/` is gitignored, so nothing there is ever committed. Any other local path also works, since `build.json` points at it.

For Reader Rabbit 1 Deluxe (`rr1`), `retail_path` can be any of:
- the disc root copied as-is, for example `airef/games/rr1d/` containing `RR1CDWIN/`, `SETUP.EXE`, and so on
- the `RR1CDWIN` folder itself
- the disc image, for example `airef/games/rr1d.iso`

The pipeline needs `RR32.EXE` plus the asset containers next to it in `RR1CDWIN`: `RR1_256.DLL`, `RR1_SND.DLL`, `FONT.DAT`, and the `MATCH`, `TRAIN`, `SORT`, `LABEL`, and `POPUP` DLLs in both their plain and `256` variants. File name case does not matter. The pack, `rr1.tlczip`, is about 12 MB.

For Reader Rabbit 2 (`rr2`), `retail_path` can be any of:
- the disc root copied as-is, for example `airef/games/rr2d/` containing `RR2CDWIN/`
- the `RR2CDWIN` folder itself
- the disc image, for example `airef/games/rr2d.iso`

The pipeline needs `RR2_32.EXE` plus these files next to it in `RR2CDWIN`: `FONT.DAT` and the `RR2_256`, `RR2_SND`, `TITLESND`, `RR2DLL`, `RR2SOUND`, `SIGNIN`, `MAINMENU`, `RR2POP`, `POPRR2`, `POPUP`, `WM`, `WMSOUND1`, `WMSOUND2`, `VP`, `VPSOUND`, `MATCH`, `MATCHSFX`, `MATCHSND`, `DANCE`, `DANCESFX`, and `DANCESND` DLLs. File name case does not matter. The pack, `rr2.tlczip`, is about 33 MB.

For Reader Rabbit 3 (`rr3`), `retail_path` can be any of:
- the disc root copied as-is, for example `airef/games/rr3d/` containing `RR3WIN32/`
- the `RR3WIN32` folder itself
- the disc image, for example `airef/games/rr3d.iso`

The pipeline needs `RR3WIN.EXE` plus these files next to it in `RR3WIN32`: the `RR300` through `RR307`, `OPENING`, `SCOOPWHO`, `LEVEL1` through `LEVEL4`, `HNDSPK1` through `HNDSPK4`, `SNEAK1` through `SNEAK3`, and `SOUNDFX` DLLs, and the `BINTRO`, `BINTRO2`, `BMENU1`, `BMENU2`, `BMENU3`, `BELESONG`, `BSPTUNE`, and `BTYPING` `.MID` files. File name case does not matter. The 16-bit `RR3WIN16` folder is not used. The pack, `rr3.tlczip`, is about 43 MB.

For Reader Rabbit's Kindergarten (`rrk`, the Typhoon edition), `retail_path` can be any of:
- the disc root copied as-is, for example `airef/games/rrk/`, which holds two directories the pipeline reads: `TYPHOON/` and `LIBS/`
- a folder that contains both `TYPHOON/` and `LIBS/`
- the disc image, for example `airef/games/rrk.iso`

The pipeline needs `rrk32.exe`, `rrk32.ini`, and `surf.smk` in `TYPHOON/`, plus `mainmenu.trl` in `TYPHOON/` and the other 40 `.trl` OLE libraries in `LIBS/` (`Common`, `Intro`, `Items`, `Closing`, `Pop`, `Practice`, `Progress`, `signin`, `Path1A` through `Path5E`, and the rest). File name case does not matter. The pack, `rrk.tlczip`, is about 81 MB.

For Reader Rabbit's 1st Grade (`rrf`), `retail_path` can be any of:
- the disc root copied as-is, for example `airef/games/rrf/`
- the disc image, for example `airef/games/rrf.iso`

The pipeline needs `RRF.EXE`, `RRF.INI`, and `EDATA_HD.DF` in the disc root, plus `EDATA_CD.DF` in `DATA/` and the 35 Smacker movies in `DATA/MOVIES/` (`OPENING`, `TRANSIT`, `CLOCKHRS`, and `FINALE` folders). An installed copy works only if it also holds `DATA/`. File name case does not matter. The pack, `rrf.tlczip`, is about 160 MB (mostly sound and the transcoded movies).

For Reader Rabbit's 2nd Grade (`rrs`), `retail_path` can be any of:
- the disc root copied as-is, for example `airef/games/rrs/`, which holds two directories the pipeline reads: `RR2G/` and `DATA/` (with `DATA/SKILLWAY/`)
- a folder that contains both `RR2G/` and `DATA/`
- the disc image, for example `airef/games/rrs.iso`

The pipeline needs `RR2GW32.EXE` in `RR2G/`; `RR2G.INI`, 28 `.RSC` resource files, and six `.SMK` movies (`RRINTR2`, `COMETS`, `OPENS`, `SONG1`, `SONG2`, `CLOSING`) in `DATA/`; and `SW01.RSC` through `SW30.RSC` in `DATA/SKILLWAY/`. File name case does not matter. The 16-bit `RR2GW16.EXE` is not used. The retail files are named `RR2G*`, but this is not Reader Rabbit 2. The pack, `rrs.tlczip`, is about 94 MB.

The retail Record and Playback feature of the journal, which records the player's voice, is not ported: its controls are hidden and no microphone is used.

### 2. Configure `build.json`
Copy `example-build.json` to `build.json` (gitignored). For each game, set `retail_path` (relative to the repo root or absolute) and `enabled`. Games that are disabled, or that have no retail path, are skipped and stay disabled in the launcher.

All six packs together are about 424 MB. Sound is stored as Ogg Vorbis.

Every game needs `ffmpeg` with the `libvorbis` encoder on `PATH`; the build stops before extracting anything when it is missing.

Reader Rabbit 3 also needs `fluidsynth` on `PATH` and a General MIDI soundfont that you supply: set `soundfont_path` on the `rr3` entry. The extraction renders the retail MIDI music with it; the soundfont itself is not shipped.

Reader Rabbit's Kindergarten needs `ffmpeg` and `ffprobe` on `PATH`, with the `libtheora` and `libvorbis` encoders, to turn the intro movie (`surf.smk`) into Ogg Theora video. It also needs a TrueType serif font such as Times New Roman or Liberation Serif: set `font_path` on the `rrk` entry. The retail libraries are read with `olefile`, which `uv sync` installs. The extraction reports a clear error when any of these is missing.

Reader Rabbit's 1st Grade needs `ffmpeg` and `ffprobe` on `PATH`, with the `libtheora` and `libvorbis` encoders, to turn its Smacker movies into Ogg Theora video. It needs no font or soundfont.

Reader Rabbit's 2nd Grade likewise needs `ffmpeg` and `ffprobe` on `PATH`, with the `libtheora` and `libvorbis` encoders, for its six movies, and no font or soundfont.

### 3. Extract resources into packs
```
uv sync
uv run python -m pipeline.build_portal build.json portal/retail
```
This fingerprints each enabled retail copy and writes `portal/retail/<game_id>.tlczip` plus `portal/retail/registry.json`, which lists the games the launcher enables. Packs for games that are no longer enabled are deleted.

The launcher shows each game's menu screen by default. To show box covers instead, put images named `<game_id>.jpeg` (or `.jpg`, `.png`) in `airef/cover/`. The build writes a copy scaled to 500x500 to `portal/retail/<game_id>.cover`, and any game without a cover keeps its menu screen, scaled down to 500 pixels wide. The launcher then shrinks the tiles so every game fits on one screen. `./debug.sh` refreshes the covers on every launch. If your `portal/export_presets.cfg` predates covers, add `retail/*.cover` to both `include_filter` lines.

To extract a single game by hand, and also write a readable catalog of everything extracted:
```
uv run python -m pipeline.games.rr1.extract <retail_path> portal/retail/rr1.tlczip work/catalog/rr1
uv run python -m pipeline.games.rr2.extract <retail_path> portal/retail/rr2.tlczip work/catalog/rr2
uv run python -m pipeline.games.rr3.extract <retail_path> portal/retail/rr3.tlczip work/catalog/rr3
uv run python -m pipeline.games.rrk.extract <retail_path> portal/retail/rrk.tlczip work/catalog/rrk
uv run python -m pipeline.games.rrf.extract <retail_path> portal/retail/rrf.tlczip work/catalog/rrf
uv run python -m pipeline.games.rrs.extract <retail_path> portal/retail/rrs.tlczip work/catalog/rrs
```
The `rr3` extractor reads `soundfont_path` and the `rrk` extractor reads `font_path` from `build.json`. If you build a pack this way, also run `pipeline.build_portal` so `registry.json` lists it.

For development, `./debug.sh` runs the extraction if `portal/retail/registry.json` is missing, then opens the portal in Godot.

The bar left of a game has four buttons. Games returns to the launcher, Options opens or closes the game's own options, and Show briefly flashes everything you can click. Hold Fast (or F10) to fast-forward with the sound muted; movies end at once. It speeds up gameplay too. Set the speed (1 to 16) with `fast_forward/speed` under `[portal]` in `portal/project.godot`.

### 4. Release build
Prerequisites:
- `godot` (4.7) on `PATH`, with the matching export templates installed
- for the APK, the Android SDK configured in Godot's editor settings, plus a release keystore. Set it in the local `portal/export_presets.cfg` (`keystore/release`, `keystore/release_user`, `keystore/release_password`) or through the `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, and `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD` environment variables.

To bump the version, run `portal/update_version.sh <X.Y.Z|--major|--minor|--patch>`. The build refuses to run if `project.godot` and `export_presets.cfg` disagree on the version.

Then run:
```
./build_portal.sh release
```
On the first run, `portal/export_presets.cfg` (gitignored) is created from `export_presets.cfg.template`. The script extracts the enabled games, imports the portal, runs the portal test suite, and exports:
- `dist/tlc-portal.x86_64` (Linux, with the pack embedded)
- `dist/tlc-portal.apk` (Android, arm64)

Use `./build_portal.sh debug` for debug exports. Debug and release share the same packs, and a game is extracted again only when its retail files, extraction code, soundfont or font, or tool versions change. Add `--rebuild` to extract every game anyway.

A release build stops at once if the keystore settings are missing.

Extracted assets and exports never leave your machine through this repository: `airef/`, `portal/retail/`, `work/`, and `dist/` are gitignored, and `tools/check_clean_room.py` blocks commits that contain retail bytes.

## Requirements
- [uv](https://docs.astral.sh/uv/) and Python 3.12 or newer
- Godot 4.7

## Development
- `uv sync`
- `uv run python -m pytest pipeline/tests -q`
- `tools/check_all.sh` runs the clean-room check, repository validation, pipeline tests, and Godot suites in one command; it works with or without retail files and packs
- Long tests (full retail extractions and the lifecycle stress) are opt-in: `tools/check_all.sh --full`
- `tools/install_hooks.sh` to install the clean-room pre-commit hook
