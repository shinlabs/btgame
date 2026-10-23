#!/usr/bin/env bash
# Opens the hero preview in live mode from any directory.
# Usage: bash scenes/dev/iterations/hero_cutout/live.sh [--animation=run_level1] [--sword] [--bow]
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../../../.." && pwd)"
GODOT="${GODOT_BIN:-$PROJECT_DIR/../Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe}"
if [[ ! -f "$GODOT" ]]; then
    echo "Godot introuvable : $GODOT (définis GODOT_BIN)" >&2
    exit 1
fi
# The live preview runs rebuild_hero.sh itself; on Windows a bare "bash" can
# resolve to WSL, so hand over the Git Bash that launched this script.
if command -v cygpath >/dev/null 2>&1; then
    export BTGAME_BASH="$(cygpath -w "$BASH")"
else
    export BTGAME_BASH="$BASH"
fi
exec "$GODOT" --path "$PROJECT_DIR" res://scenes/dev/iterations/hero_cutout/hero_cutout.tscn -- --live "$@"
