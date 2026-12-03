#!/usr/bin/env bash
set -euo pipefail

export JAVA_HOME="${HOME}/.sdkman/candidates/java/25.0.5.1+2-tem"
export PATH="${JAVA_HOME}/bin:${PATH}"

ROOT_DIR="$(pwd)"
GHIDRA_DIR="/opt/ghidra"
ISO_EXE="airef/games/rr1d/RR1CDWIN/RR32.EXE"
PROJ_DIR="${ROOT_DIR}/work/ghidra_proj"
OUT_DIR="${ROOT_DIR}/work/decomp"

rm -rf "$PROJ_DIR" "$OUT_DIR"
mkdir -p "$PROJ_DIR" "$OUT_DIR"

"$GHIDRA_DIR/support/analyzeHeadless" \
    "$PROJ_DIR" rr1_decomp \
    -import "$ISO_EXE" \
    -scriptPath "${ROOT_DIR}/tools" \
    -postScript GhidraExport.java "$OUT_DIR"

uv run tools/split_decomp.py