#!/bin/bash
set -euo pipefail

PYTEST_ARGUMENTS=()
GODOT_ARGUMENTS=()
if [[ $# -eq 1 && "$1" == "--full" ]]; then
	PYTEST_ARGUMENTS=(-m "")
	GODOT_ARGUMENTS=(--lifecycle)
elif [[ $# -ne 0 ]]; then
	echo "Usage: $0 [--full]" >&2
	exit 1
fi

if ! command -v uv >/dev/null 2>&1; then
	echo "Error: uv is not on PATH." >&2
	exit 1
fi

if ! command -v godot >/dev/null 2>&1; then
	echo "Error: godot is not on PATH. Install Godot 4.7 and put the 'godot' executable on PATH." >&2
	exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

STEP_TOTAL=4

echo "== 1/${STEP_TOTAL} clean-room check"
uv run python tools/check_clean_room.py --staged

echo "== 2/${STEP_TOTAL} repository validation"
uv run python tools/validate_repo.py

echo "== 3/${STEP_TOTAL} pipeline tests"
uv run python -m pytest pipeline/tests -q "${PYTEST_ARGUMENTS[@]}"

echo "== 4/${STEP_TOTAL} Godot suites"
uv run python portal/testing/run_tests.py "${GODOT_ARGUMENTS[@]}"

echo "all checks passed"
