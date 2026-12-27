# The Learning Company Portal

## Goal
One Godot 4.7 project that ships as a single Linux binary and a single Android APK. At build time it reads `build.json`, runs every retail copy the builder owns through a Python extraction pipeline, bundles the extracted assets, and enables those games in a launcher. The first and reference game is a from-scratch reimplementation of Reader Rabbit 1 Deluxe (`rr1`) in human-readable GDScript.

The retail decompilation is a research source only. None of its code, function numbers, global addresses, or state-struct layout appear in the new game.

## Active Checklist
RR1 is complete. RR2 (`rr2`), Reader Rabbit 3 (`rr3`), Reader Rabbit's Kindergarten (`rrk`), and Reader Rabbit's 1st Grade (`rrf`) are built and await the user's walkthroughs (`RR2-38`, `RR3-45`, `RRK-76`, `RRF-73`); pack size (`RRK-77`, `RRF-74`) waits for those. The active checklist is Reader Rabbit's 2nd Grade (`rrs`), still in progress: the tower room, transitions, and entrances are placeholders (`RRS-15b` part two, `RRS-20`, `RRS-21`), leftovers wait for the user's answers (`RRS-72`), and the walkthrough (`RRS-75`) and pack size (`RRS-76`) follow. It is in `airef/rrs/checklist/`, session prompts `airef/rrs/prompt/` (start from `00-common.md`). Work only the `RRS-NN` item or items named by the session prompt (or the earliest unchecked item if none was named), then stop. `rr2` is Reader Rabbit 2; `rrs` is Reader Rabbit's 2nd Grade, whose retail files are named `RR2G*`. The RRF checklist is `airef/rrf/checklist/`, prompts `airef/rrf/prompt/`. The RRK checklist is `airef/rrk/checklist/`, prompts `airef/rrk/prompt/`. The RR3 and RR2 checklists and RR1 round-4 docs stay as models.

The RR1 round-4 docs (`airef/rr1/round-4/`, specs in `spec/`) are reference material only: read them by section when an RR2 item cites them as the model.

## Layout
```
.gitignore
CLAUDE.md                    this guide (GEMINI.md points here)
README.md
LICENSE.txt
game-list.md                 port and tablet UX matrix (documentation only)
example-build.json           template for the gitignored build.json (which games to build, retail paths)
pyproject.toml / uv.lock     single uv project for pipeline and tools
build_portal.sh              build.json -> extraction -> Godot export
debug.sh                     extraction if missing -> launch portal in editor/run
pipeline/                    Python extraction pipeline
  build_portal.py            build.json -> packs and registry.json
  launcher_covers.py         airef/cover/<game_id>.jpeg -> portal/retail/<game_id>.cover, optional
  tlc/                       shared TLC format readers and pack writer
  games/rr1/                 RR1 fingerprint, extraction, data tables, research dumps
  games/rr2/                 RR2 fingerprint, extraction, data tables, research dumps
  games/rr3/                 RR3 fingerprint, extraction, data tables, research dumps
  games/rrk/                 RRK fingerprint, OLE library extraction, data tables, research dumps
  games/rrf/                 RRF fingerprint, .DF container extraction, movies, data tables, research dumps
  games/rrs/                 RRS fingerprint, NE resource readers, data tables, extraction, research dumps
  tests/
tools/
  decomp.sh                  research only: headless Ghidra -> work/decomp/
  GhidraExport.java
  split_decomp.py
  borland_rtti.py            opt-in Borland class-name labels for a decomp (RRS)
  check_clean_room.py
  check_all.sh               clean-room check, validation, pipeline tests, Godot suites
  install_hooks.sh
  validate_repo.py
  api_digest.py              public GDScript API digest -> work/digest/
  rr1_context.sh             regenerate RR1 digests and per-activity research briefs
  rr2_context.sh             regenerate RR2 digests and per-area research briefs
  game_context.sh            generic form of the two above: tools/game_context.sh <rr1|rr2|rr3|rrk|rrf|rrs>
portal/                      Godot 4.7 project
  engine/tlc/                shared TLC runtime for all games
  script/                    launcher, game host, and portal singletons
  testing/                   headless Godot suites (run_tests.py)
  game/rr1/                  Reader Rabbit 1 module (complete)
  game/rr2/                  Reader Rabbit 2 module
  game/rr3/                  Reader Rabbit 3 module
  game/rrk/                  Reader Rabbit's Kindergarten module
  game/rrf/                  Reader Rabbit's 1st Grade module
  game/rrs/                  Reader Rabbit's 2nd Grade module
  retail/                    gitignored build output: registry.json + <game_id>.tlczip
work/                        gitignored scratch: decomp, catalogs, reference captures
dist/                        gitignored exports
airef/                       gitignored retail inputs and research docs
```

## Key Commands
- Sync the Python environment: `uv sync`
- Run pipeline tests: `uv run python -m pytest pipeline/tests -q` (skips `slow` full retail extractions; add `-m ""` for all)
- Run Godot suites: `uv run python portal/testing/run_tests.py` (sharded; `--lifecycle` adds the retail lifecycle stress)
- Run every check: `tools/check_all.sh`, or `tools/check_all.sh --full` with the long tests
- Tests stay near instant. Longer checks are opt-in or left to the user's walkthrough.
- Run a pipeline module: `uv run python -m pipeline.<module>`
- Clean-room check: `uv run python tools/check_clean_room.py` (add `--staged` to include staged changes)
- Session context, RR2 (digests `work/digest/rr2_*.md`, briefs `work/research/rr2/screens/`): `tools/rr2_context.sh`. RR1 (`work/digest/core_api.md`, `work/research/rr1/screens/`): `tools/rr1_context.sh`. Read these instead of whole source or decomp files.
- Install the pre-commit hook: `tools/install_hooks.sh`
- Decompile the retail EXE for research: `JAVA_HOME=<jdk> tools/decomp.sh <ghidra_dir> <retail_exe_path> <output_dir> <file_prefix> <game_id>` (topic rules from `pipeline/games/<game_id>/research/decomp_topics.py`). RR1: `tools/decomp.sh /opt/ghidra airef/games/rr1d/RR1CDWIN/RR32.EXE work/decomp rr32 rr1`. RR2: `tools/decomp.sh /opt/ghidra airef/games/rr2d/RR2CDWIN/RR2_32.EXE work/decomp/rr2 rr2_32 rr2`. RR3: `JAVA_HOME=$HOME/.sdkman/candidates/java/21.0.13.1+2-tem tools/decomp.sh /opt/ghidra airef/games/rr3d/RR3WIN32/RR3WIN.EXE work/decomp/rr3 rr3win rr3`. RRK: `JAVA_HOME=$HOME/.sdkman/candidates/java/21.0.13.1+2-tem tools/decomp.sh /opt/ghidra airef/games/rrk/TYPHOON/rrk32.exe work/decomp/rrk rrk32 rrk msvc` (the `msvc` option adds function gap fill and RTTI vtable labels). RRF: `JAVA_HOME=$HOME/.sdkman/candidates/java/21.0.13.1+2-tem tools/decomp.sh /opt/ghidra airef/games/rrf/RRF.EXE work/decomp/rrf rrf rrf borland` (the `borland` option adds gap fill for unaligned Borland functions). RRS: `JAVA_HOME=$HOME/.sdkman/candidates/java/21.0.13.1+2-tem tools/decomp.sh /opt/ghidra airef/games/rrs/RR2G/RR2GW32.EXE work/decomp/rrs rrs rrs borland`. Re-split only: `uv run python tools/split_decomp.py <output_dir> <file_prefix> <game_id>`

## Rules
1. Formats first, with assertions. No Godot gameplay code until the pipeline round-trips every resource and has tests pinned to verified facts.
2. Indices, not colors. Keep 8-bit palette indices plus a separate alpha channel all the way to the GPU. The active screen palette is applied by one shader.
3. One global animation clock. All actors step in lockstep at 100 ms.
4. One name table per game. Raw resource IDs (`RR1_256:611`) appear in exactly one file per game. Everything else uses readable names.
5. Behavior spec before code. Every screen and activity gets a written behavior spec before it is implemented. The spec is the contract the tests check.
6. Reference captures. Compare against retail ground truth (screenshots and sound sequences) rather than memory.
7. Games are isolated. A game is a subtree under the portal; leaving a game frees that subtree, and no game state lives in autoloads.

## Code And Doc Rules
- No comments in new or updated code. Preserve existing comments when editing.
- Never single-character variable names. Loop indices are doubled (`ii`, `jj`). Do not abbreviate (`texture`, not `tex`; `position`, not `pos`).
- Split any file growing past about 400 lines into smaller modules with clear responsibilities.
- Python: `os.path.join`, never `pathlib` `/` joining. Any CLI that processes N items prints `X/N` progress. Use `uv`; add dependencies with separate `uv add <pkg>` calls; never `uv pip install`.
- Shell: never `${VAR:-x}`, `${VAR-x}`, `${VAR:=x}`, `${VAR=x}`, and never assign fallback defaults. Use `set -euo pipefail` and validate required arguments explicitly.
- GDScript: typed where it helps readability, `snake_case` files, `class_name` for reusable engine types, script-only scenes via `static func init_container()`.
- Docs: no emdashes.

## Copyright Boundary
- Never tracked in git: retail files, extracted assets, decomp output, packs, exports, reference captures. Paths: `airef/`, `work/`, `portal/retail/`, `dist/`, `*.tlczip`.
- Game data tables (word lists, word-picture table, sorter masks, UI strings) are extracted at build time from the builder's own retail files. They are never pasted into tracked files, tests, or docs beyond the few short identifiers needed to describe behavior.
- Tracked code may contain facts needed to drive the retail assets: resource IDs, coordinates, timings, track indices, rules of play. These live only in the per-game name table and behavior scripts.
- `tools/check_clean_room.py` runs as a pre-commit hook and fails on any tracked retail bytes or forbidden paths. Run it and `git status` before finishing any session.
- `airef/` stays fully gitignored. Never add negation rules for it.
