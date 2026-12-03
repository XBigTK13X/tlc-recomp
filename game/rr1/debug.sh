#!/bin/bash
set -euo pipefail

SCRIPT_DIRECTORY="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

if [[ ! -f "${SCRIPT_DIRECTORY}/assets/manifest.json" ]] || [[ ! -f "${SCRIPT_DIRECTORY}/assets/gamedata.json" ]]; then
	echo "Error: Extracted assets are missing under assets/." >&2
	exit 1
fi

godot --path "${SCRIPT_DIRECTORY}"
