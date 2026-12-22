#!/bin/bash
set -euo pipefail

if ! command -v godot >/dev/null 2>&1; then
	echo "Error: godot is not on PATH. Install Godot 4.7 and put the 'godot' executable on PATH." >&2
	exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORTAL_DIRECTORY="${REPO_ROOT}/portal"
RETAIL_DIRECTORY="${PORTAL_DIRECTORY}/retail"

cd "${REPO_ROOT}"

if ! uv run python -m pipeline.build_portal --check "${REPO_ROOT}/build.json" "${RETAIL_DIRECTORY}"; then
	echo "Extracting games enabled in build.json into ${RETAIL_DIRECTORY}"
	uv run python -m pipeline.build_portal "${REPO_ROOT}/build.json" "${RETAIL_DIRECTORY}"
	godot --headless --path "${PORTAL_DIRECTORY}" --import
else
	uv run python -m pipeline.launcher_covers "${RETAIL_DIRECTORY}"
fi

godot --path "${PORTAL_DIRECTORY}" "$@"
