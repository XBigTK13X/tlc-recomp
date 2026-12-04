#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
	echo "Usage: $0 <debug|release>" >&2
	exit 1
fi

BUILD_MODE="$1"
if [[ "${BUILD_MODE}" != "debug" ]] && [[ "${BUILD_MODE}" != "release" ]]; then
	echo "Error: build mode must be 'debug' or 'release', got '${BUILD_MODE}'" >&2
	exit 1
fi

if ! command -v godot >/dev/null 2>&1; then
	echo "Error: godot is not on PATH. Install Godot 4.7 and put the 'godot' executable on PATH." >&2
	exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PORTAL_DIRECTORY="${REPO_ROOT}/portal"
RETAIL_DIRECTORY="${PORTAL_DIRECTORY}/retail"
OUTPUT_DIRECTORY="${REPO_ROOT}/dist"
PROJECT_FILE="${PORTAL_DIRECTORY}/project.godot"
PRESETS_FILE="${PORTAL_DIRECTORY}/export_presets.cfg"
TEMPLATE_FILE="${PORTAL_DIRECTORY}/export_presets.cfg.template"
BUILD_CONFIG="${REPO_ROOT}/build.json"
LINUX_OUTPUT="${OUTPUT_DIRECTORY}/tlc-portal.x86_64"
ANDROID_OUTPUT="${OUTPUT_DIRECTORY}/tlc-portal.apk"

cd "${REPO_ROOT}"

if [[ ! -f "${BUILD_CONFIG}" ]]; then
	echo "Error: ${BUILD_CONFIG} is missing. Copy example-build.json to build.json and set the retail paths you own." >&2
	exit 1
fi

if [[ ! -f "${PRESETS_FILE}" ]]; then
	cp "${TEMPLATE_FILE}" "${PRESETS_FILE}"
	echo "Created ${PRESETS_FILE} from the template"
fi

PROJECT_VERSION="$(sed -n 's/^config\/version="\([^"]*\)"$/\1/p' "${PROJECT_FILE}" | head -n 1)"
PRESETS_VERSION="$(sed -n 's/^version\/name="\([^"]*\)"$/\1/p' "${PRESETS_FILE}" | head -n 1)"
if [[ -z "${PROJECT_VERSION}" ]] || [[ "${PROJECT_VERSION}" != "${PRESETS_VERSION}" ]]; then
	echo "Error: ${PRESETS_FILE} version/name '${PRESETS_VERSION}' does not match project.godot config/version '${PROJECT_VERSION}'. Run portal/update_version.sh." >&2
	exit 1
fi

echo "== 1/4 extract games enabled in build.json"
uv run python -m pipeline.build_portal "${BUILD_CONFIG}" "${RETAIL_DIRECTORY}"

echo "== 2/4 import portal resources"
godot --headless --path "${PORTAL_DIRECTORY}" --import

echo "== 3/4 run portal tests"
uv run python "${PORTAL_DIRECTORY}/testing/run_tests.py"

echo "== 4/4 export ${BUILD_MODE} builds"
mkdir -p "${OUTPUT_DIRECTORY}"
rm -f "${LINUX_OUTPUT}" "${ANDROID_OUTPUT}"
godot --headless --path "${PORTAL_DIRECTORY}" "--export-${BUILD_MODE}" "Linux" "${LINUX_OUTPUT}"
godot --headless --path "${PORTAL_DIRECTORY}" "--export-${BUILD_MODE}" "Android" "${ANDROID_OUTPUT}"

for ARTIFACT in "${LINUX_OUTPUT}" "${ANDROID_OUTPUT}"; do
	if [[ ! -s "${ARTIFACT}" ]]; then
		echo "Error: export did not produce ${ARTIFACT}" >&2
		exit 1
	fi
done
chmod +x "${LINUX_OUTPUT}"

echo "Created:"
echo "  ${LINUX_OUTPUT}"
echo "  ${ANDROID_OUTPUT}"
