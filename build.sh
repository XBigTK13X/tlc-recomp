#!/usr/bin/env bash
set -euo pipefail

echo "Lifting Reader Rabbit 1 Deluxe native core"
uv run python tools/lift_c.py

echo "Building Godot 4.7 GDExtension"
cmake -S native/gdext -B work/build_gdext -G Ninja
cmake --build work/build_gdext
