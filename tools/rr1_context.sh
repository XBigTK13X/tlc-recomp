#!/bin/bash
set -euo pipefail

if [[ $# -ne 0 ]]; then
	echo "Usage: $0" >&2
	exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

RESEARCH_DIR="work/research/rr1"
DECOMP_DIR="work/decomp"
DIGEST_DIR="work/digest"
BRIEF_DIR="${RESEARCH_DIR}/screens"
DECOMP_PREFIX="rr32"

for required in "${RESEARCH_DIR}/screen_tables.md" "${DECOMP_DIR}/${DECOMP_PREFIX}_decompiled.c" "${DECOMP_DIR}/by_topic"; do
	if [[ ! -e "${required}" ]]; then
		echo "Error: ${required} is missing. Run tools/decomp.sh, tools/split_decomp.py, and pipeline.games.rr1.research first." >&2
		exit 1
	fi
done

SCREENS=(
	"match|Match|MATCH256,MATCH|activity_match.c"
	"label|Label|LABEL256,LABEL|activity_label.c"
	"sort|Sorter|SORT256,SORT|activity_sort.c"
	"train|Train|TRAIN256,TRAIN|activity_train.c"
)
AREAS=(match label screen overlay)
STEP_TOTAL=$((1 + ${#AREAS[@]} + ${#SCREENS[@]}))
STEP=1

echo "context ${STEP}/${STEP_TOTAL}: ${DIGEST_DIR}/core_api.md"
uv run python tools/api_digest.py portal "${DIGEST_DIR}/core_api.md" engine/ game/rr1/rr1_ game/rr1/screen/rr1_screen testing/run_tests.gd testing/suites/ | tail -1

for area in "${AREAS[@]}"; do
	STEP=$((STEP + 1))
	echo "context ${STEP}/${STEP_TOTAL}: ${DIGEST_DIR}/rr1_${area}_api.md"
	uv run python tools/api_digest.py portal "${DIGEST_DIR}/rr1_${area}_api.md" "game/rr1/${area}/" | tail -1
done

for entry in "${SCREENS[@]}"; do
	IFS='|' read -r name title packs topics <<< "${entry}"
	STEP=$((STEP + 1))
	echo "context ${STEP}/${STEP_TOTAL}: ${BRIEF_DIR}/${name}.md"
	uv run python -m pipeline.tlc.research.screen_brief "${RESEARCH_DIR}" "${DECOMP_DIR}" "${BRIEF_DIR}/${name}.md" --decomp-prefix "${DECOMP_PREFIX}" --title "${title}" --packs "${packs}" --topics "${topics}" | tail -1
done
