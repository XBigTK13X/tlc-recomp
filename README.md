# The Learning Company Portal

This project ports Learning Company games that do not run well under Wine, DOSBox, and similar layers to modern platforms. The result is one Godot 4.7 portal that ships as a Linux binary and an Android APK, with a launcher for every game you own.

No copyrighted material is provided. The games are reimplemented as readable GDScript, and their art, sound, and data are extracted at build time from your own retail copies.

## Building From Your Own Retail Copies
1. Copy the contents of each retail disc (or the ISO) to a local folder.
2. Copy `example-build.json` to `build.json` (gitignored) and set each game's `retail_path` and `enabled`.
3. Run the build. The extraction pipeline fingerprints each retail copy, extracts its assets into `portal/retail/`, and exports the portal with those games enabled. Games without a retail copy stay disabled.

Extracted assets and exports never leave your machine through this repository: `portal/retail/`, `work/`, and `dist/` are gitignored, and `tools/check_clean_room.py` blocks commits that contain retail bytes.

## Requirements
- [uv](https://docs.astral.sh/uv/) and Python 3.12 or newer
- Godot 4.7

## Development
- `uv sync`
- `uv run python -m pytest pipeline/tests -q`
- `tools/install_hooks.sh` to install the clean-room pre-commit hook
