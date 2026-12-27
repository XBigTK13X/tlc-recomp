#!/bin/bash
set -euo pipefail

if [[ $# -ne 1 ]]; then
	echo "Usage: $0 <game_id>   (rr1, rr2, rr3, rrk, rrf, rrs)" >&2
	exit 1
fi

GAME_ID="$1"
if [[ ! "${GAME_ID}" =~ ^[a-z0-9_]+$ ]]; then
	echo "Error: invalid game id '${GAME_ID}'" >&2
	exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

if [[ ! -f "pipeline/games/${GAME_ID}/research/context_areas.py" ]]; then
	echo "Error: pipeline/games/${GAME_ID}/research/context_areas.py not found" >&2
	exit 1
fi

PLAN="$(uv run python -m pipeline.tlc.research.context_plan "${GAME_ID}")"

RESEARCH_DIR=""
DECOMP_DIR=""
DECOMP_PREFIX=""
DIGEST_DIR=""
BRIEF_DIR=""
BRIEF_MODULE=""
HINT=""
CORE_NAME=""
CORE_SCOPES=""
REQUIRED=()
AREAS=()
SCREENS=()

while IFS='|' read -r kind first second third fourth fifth; do
	case "${kind}" in
		research_dir) RESEARCH_DIR="${first}" ;;
		decomp_dir) DECOMP_DIR="${first}" ;;
		decomp_prefix) DECOMP_PREFIX="${first}" ;;
		digest_dir) DIGEST_DIR="${first}" ;;
		brief_dir) BRIEF_DIR="${first}" ;;
		brief_module) BRIEF_MODULE="${first}" ;;
		hint) HINT="${first}" ;;
		core) CORE_NAME="${first}"; CORE_SCOPES="${second}" ;;
		required) REQUIRED+=("${first}") ;;
		area) AREAS+=("${first}|${second}|${third}") ;;
		brief) SCREENS+=("${first}|${second}|${third}|${fourth}|${fifth}") ;;
		*) echo "Error: unknown plan line '${kind}'" >&2; exit 1 ;;
	esac
done <<< "${PLAN}"

for required in "${REQUIRED[@]}"; do
	if [[ ! -e "${required}" ]]; then
		echo "Error: ${required} is missing. ${HINT}" >&2
		exit 1
	fi
done

STEP_TOTAL=$((1 + ${#AREAS[@]} + ${#SCREENS[@]}))
STEP=1

read -r -a CORE_SCOPE_LIST <<< "${CORE_SCOPES}"
echo "context ${STEP}/${STEP_TOTAL}: ${DIGEST_DIR}/${CORE_NAME}"
uv run python tools/api_digest.py portal "${DIGEST_DIR}/${CORE_NAME}" "${CORE_SCOPE_LIST[@]}" | tail -1

for entry in "${AREAS[@]}"; do
	IFS='|' read -r area digest_name folder <<< "${entry}"
	STEP=$((STEP + 1))
	if [[ ! -d "portal/${folder}" ]]; then
		echo "context ${STEP}/${STEP_TOTAL}: skip ${DIGEST_DIR}/${digest_name} (no portal/${folder})"
		continue
	fi
	echo "context ${STEP}/${STEP_TOTAL}: ${DIGEST_DIR}/${digest_name}"
	uv run python tools/api_digest.py portal "${DIGEST_DIR}/${digest_name}" "${folder}" | tail -1
done

for entry in "${SCREENS[@]}"; do
	IFS='|' read -r name title packs topics scene <<< "${entry}"
	STEP=$((STEP + 1))
	echo "context ${STEP}/${STEP_TOTAL}: ${BRIEF_DIR}/${name}.md"
	extra=()
	if [[ "${BRIEF_MODULE}" == "pipeline.tlc.research.scene_brief" ]]; then
		extra=(--scene "${scene}")
	fi
	uv run python -m "${BRIEF_MODULE}" "${RESEARCH_DIR}" "${DECOMP_DIR}" "${BRIEF_DIR}/${name}.md" --decomp-prefix "${DECOMP_PREFIX}" --title "${title}" --packs "${packs}" --topics "${topics}" "${extra[@]}" | tail -1
done
