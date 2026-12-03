# Reader Rabbit 1 Deluxe (Godot 4.7 Port)

## Project Structure
- `game/rr1/`: Godot 4.7 project (`project.godot`, `scene/`, `script/`, `assets/`, `testing/`).
- `src/rr1/`: Python asset extraction tools (`ne.py`, `pmap.py`, `aseq.py`, `nfnt.py`, `gamedata.py`, `extract.py`).
- `work/decomp/`: Ghidra decompilation of `RR32.EXE` (`rr32_decompiled.c`, `rr32_index.json`, `rr32_strings.json`, `data_tables.json`, and `by_topic/*.c`).
- `airef/rr1/`:
  - `airef/rr1/arch/`: Architecture, decompilation reference, launch research, and 1:1 retail parity audits (`decomp-reference.md`, `launch-research.md`, `parity-pipeline.md`, `parity-engine-and-ui.md`, `parity-minigames.md`).
  - `airef/rr1/round-1/`: Initial-pass implementation prompts (`01-setup.md` .. `07-scenes.md`).
  - `airef/rr1/round-2/`: Sequenced 1:1 retail parity task prompts (`01-pipeline.md` .. `06-verify.md`).
- `airef/games/rr1d/`: Local retail ISO contents (`RR1CDWIN/`).

## Research & Reference Notes
- Check `airef/rr1/arch/` before re-inspecting `airef/games/rr1d/RR1CDWIN/` or `work/decomp/`:
  - `airef/rr1/arch/parity-pipeline.md`: End-to-end `extract -> decompile -> godot` pipeline, retail NE/PE inventory, binary formats (`RRGB`, `PMAP`, `ASEQ`, `NFNT`, `PTR_DAT_0044164c` 70-entry word-picture table), and extractor bugs.
  - `airef/rr1/arch/parity-engine-and-ui.md`: `ASEQ` opcodes & 100 ms tick, WinG static palettes (`0..9` & `246..255`), single-channel priority audio/phonics, `NFNT` fonts, Boot/Title, Sign-In, Station Hub, and Control Panel / `POPUP256` modals.
  - `airef/rr1/arch/parity-minigames.md`: Exact retail mechanics, coordinates, state machines, and discrepancies for Match (6 levels), Label, Sorter, and Train.
  - `airef/rr1/arch/decomp-reference.md`: `RR32.EXE` function addresses, 2-slot state machine, cutscene opcodes, `ASEQ` opcodes, and resource IDs.
  - `airef/rr1/arch/launch-research.md`: TLC logo (`bg_500` + `ASEQ 500`), exterior walk-up (`bg_600` + `ASEQ 600` + `ASEQ 607` with palette `600`), and entrance (`bg_601`).

## Code & Style Conventions
- Modify existing files in `game/rr1/` in place.
- Use descriptive variable names (no single-character names; use `ii`, `jj` for loop indices).
- Do not add inline comments to new or updated code.
- Verify changes with `godot --headless --path game/rr1 --script res://testing/verify_project.gd`.
