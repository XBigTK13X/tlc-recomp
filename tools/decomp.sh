#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 5 ] && [ "$#" -ne 6 ]; then
    echo "usage: tools/decomp.sh <ghidra_dir> <retail_exe_path> <output_dir> <file_prefix> <game_id> [msvc|borland]" >&2
    echo "requires JAVA_HOME pointing at a JDK supported by the Ghidra install" >&2
    exit 2
fi

if [ -z "${JAVA_HOME:+set}" ]; then
    echo "JAVA_HOME is not set" >&2
    exit 2
fi

GHIDRA_DIR="$(realpath "$1")"
RETAIL_EXE="$(realpath "$2")"
mkdir -p "$3"
OUT_DIR="$(realpath "$3")"
FILE_PREFIX="$4"
GAME_ID="$5"
POST_SCRIPTS=()
if [ "$#" -eq 6 ]; then
    case "$6" in
        msvc) POST_SCRIPTS=(-postScript GhidraMsvcRecover.java) ;;
        borland) POST_SCRIPTS=(-postScript GhidraBorlandRecover.java) ;;
        *)
            echo "unknown option: $6" >&2
            exit 2
            ;;
    esac
fi
TOOLS_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJ_DIR="${OUT_DIR}/ghidra_proj"

if [ ! -x "${GHIDRA_DIR}/support/analyzeHeadless" ]; then
    echo "analyzeHeadless not found under ${GHIDRA_DIR}/support" >&2
    exit 2
fi

if [ -z "$FILE_PREFIX" ] || [ -z "$GAME_ID" ]; then
    echo "file_prefix and game_id must not be empty" >&2
    exit 2
fi

if [ ! -f "${TOOLS_DIR}/../pipeline/games/${GAME_ID}/research/decomp_topics.py" ]; then
    echo "no topic rules at pipeline/games/${GAME_ID}/research/decomp_topics.py" >&2
    exit 2
fi

if [ ! -f "$RETAIL_EXE" ]; then
    echo "retail exe not found: ${RETAIL_EXE}" >&2
    exit 2
fi

export PATH="${JAVA_HOME}/bin:${PATH}"

rm -rf "$PROJ_DIR"
mkdir -p "$PROJ_DIR"

"${GHIDRA_DIR}/support/analyzeHeadless" \
    "$PROJ_DIR" "${FILE_PREFIX}_decomp" \
    -import "$RETAIL_EXE" \
    -scriptPath "$TOOLS_DIR" \
    "${POST_SCRIPTS[@]}" \
    -postScript GhidraExport.java "$OUT_DIR" "$FILE_PREFIX"

uv run python "${TOOLS_DIR}/split_decomp.py" "$OUT_DIR" "$FILE_PREFIX" "$GAME_ID"
