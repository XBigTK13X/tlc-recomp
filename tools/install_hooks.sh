#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
HOOKS_DIR="$(git -C "$REPO_ROOT" rev-parse --git-path hooks)"
case "$HOOKS_DIR" in
    /*) ;;
    *) HOOKS_DIR="${REPO_ROOT}/${HOOKS_DIR}" ;;
esac
HOOK_PATH="${HOOKS_DIR}/pre-commit"

mkdir -p "$HOOKS_DIR"
cat > "$HOOK_PATH" <<'HOOK'
#!/usr/bin/env bash
set -euo pipefail
cd "$(git rev-parse --show-toplevel)"
uv run python tools/check_clean_room.py --staged > /dev/null
HOOK
chmod +x "$HOOK_PATH"
echo "installed ${HOOK_PATH}"
