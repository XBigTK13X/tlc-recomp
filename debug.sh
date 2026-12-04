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

if [[ ! -f "${RETAIL_DIRECTORY}/registry.json" ]]; then
	echo "No ${RETAIL_DIRECTORY}/registry.json, extracting games enabled in build.json"
	uv run python -m pipeline.build_portal "${REPO_ROOT}/build.json" "${RETAIL_DIRECTORY}"
	godot --headless --path "${PORTAL_DIRECTORY}" --import
fi

godot --path "${PORTAL_DIRECTORY}" "$@"
