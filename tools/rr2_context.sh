#!/bin/bash
set -euo pipefail

if [[ $# -ne 0 ]]; then
	echo "Usage: $0" >&2
	exit 1
fi

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "${REPO_ROOT}"

RESEARCH_DIR="work/research/rr2"
DECOMP_DIR="work/decomp/rr2"
DIGEST_DIR="work/digest"
BRIEF_DIR="${RESEARCH_DIR}/screens"
DECOMP_PREFIX="rr2_32"

for required in "${RESEARCH_DIR}/screen_tables.md" "${DECOMP_DIR}/${DECOMP_PREFIX}_decompiled.c" "${DECOMP_DIR}/by_topic"; do
	if [[ ! -e "${required}" ]]; then
		echo "Error: ${required} is missing. Run tools/decomp.sh for rr2 and pipeline.games.rr2.research first." >&2
		exit 1
	fi
done

SCREENS=(
	"title|Title|RR2DLL,TITLESND,RR2SOUND,RR2_256|shell_title.c"
	"sign_in|Sign In|SIGNIN,RR2_256|shell_sign_in.c"
	"main_menu|Main Menu|MAINMENU,RR2SOUND|shell_main_menu.c"
	"popup|Popup|RR2POP,POPRR2,POPUP|overlay_popup.c"
	"word_mine|Word Mine|WM,WMSOUND1,WMSOUND2|activity_word_mine.c"
	"vowel_pond|Vowel Pond|VP,VPSOUND|activity_vp.c"
	"match|Match Patch|MATCH,MATCHSFX,MATCHSND|activity_match.c"
	"dance|Alphabet Dance|DANCE,DANCESFX,DANCESND|activity_dance.c"
)
AREAS=(screen title sign_in main_menu popup word_mine vowel_pond match dance)
STEP_TOTAL=$((1 + ${#AREAS[@]} + ${#SCREENS[@]}))
STEP=1

echo "context ${STEP}/${STEP_TOTAL}: ${DIGEST_DIR}/rr2_core_api.md"
uv run python tools/api_digest.py portal "${DIGEST_DIR}/rr2_core_api.md" engine/ game/rr2/rr2_ game/rr2/screen/rr2_screen testing/run_tests.gd testing/suites/ | tail -1

for area in "${AREAS[@]}"; do
	STEP=$((STEP + 1))
	if [[ ! -d "portal/game/rr2/${area}" ]]; then
		echo "context ${STEP}/${STEP_TOTAL}: skip ${DIGEST_DIR}/rr2_${area}_api.md (no portal/game/rr2/${area}/)"
		continue
	fi
	echo "context ${STEP}/${STEP_TOTAL}: ${DIGEST_DIR}/rr2_${area}_api.md"
	uv run python tools/api_digest.py portal "${DIGEST_DIR}/rr2_${area}_api.md" "game/rr2/${area}/" | tail -1
done

for entry in "${SCREENS[@]}"; do
	IFS='|' read -r name title packs topics <<< "${entry}"
	STEP=$((STEP + 1))
	echo "context ${STEP}/${STEP_TOTAL}: ${BRIEF_DIR}/${name}.md"
	uv run python -m pipeline.tlc.research.screen_brief "${RESEARCH_DIR}" "${DECOMP_DIR}" "${BRIEF_DIR}/${name}.md" --decomp-prefix "${DECOMP_PREFIX}" --title "${title}" --packs "${packs}" --topics "${topics}" | tail -1
done
