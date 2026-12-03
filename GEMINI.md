# Reader Rabbit 1 Deluxe (Godot 4.7 Port)

## Project Structure
- `game/rr1/`: Godot 4.7 project (`project.godot`, `scene/`, `script/`, `assets/`, `testing/`).
- `src/rr1/`: Python asset extraction tools (`ne.py`, `pmap.py`, `aseq.py`, `nfnt.py`, `gamedata.py`, `extract.py`).
- `work/decomp/`: Ghidra decompilation of `RR32.EXE` (`rr32_decompiled.c`, `rr32_index.json`, `rr32_strings.json`, `data_tables.json`, and `by_topic/*.c`).
- `airef/rr1/`: Design docs, bug reports, palette notes, and asset research (`01-setup.md` .. `06-launch.md`, `launch-research.md`).
- `airef/games/`: Reference Godot project conventions (`watt-web`).

## Research & Reference Notes
- Check `airef/rr1/` before re-inspecting `RR1CDWIN` or `work/decomp/` for already-mapped screens and resource IDs:
  - `airef/rr1/launch-research.md`: TLC logo (`bg_500` + `ASEQ 500`), exterior walk-up (`bg_600` + `ASEQ 600` + `ASEQ 607` with palette `600`), and entrance (`bg_601`).
  - `airef/rr1/decomp-reference.md`: `RR32.EXE` function addresses, 2-slot state machine, cutscene opcodes, `ASEQ` opcodes, palette/audio specs, and `manifest.json`/`gamedata.json` resource IDs.
  - `airef/rr1/04-fixes.md` & `05-palette.md`: Title screen palette mapping, Windows static system colors (`246..255`), and `popup_overlay` mouse filter rules.

## Code & Style Conventions
- Modify existing files in `game/rr1/` in place.
- Use descriptive variable names (no single-character names; use `ii`, `jj` for loop indices).
- Do not add inline comments to new or updated code.
- Verify changes with `godot --headless --path game/rr1 --script res://testing/verify_project.gd`.
