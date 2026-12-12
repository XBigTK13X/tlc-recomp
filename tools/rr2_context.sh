#!/bin/bash
set -euo pipefail

exec "$(dirname "${BASH_SOURCE[0]}")/game_context.sh" rr2
