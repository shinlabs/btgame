#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib.sh"

CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
ANIMATION_REL="${1:-assets/characters/stickman_v001/animations/idle_combat.animation.json}"

require_file "$CONFIG_FILE"
require_file "$REPO_ROOT/$ANIMATION_REL"
require_file "$SCRIPT_DIR/preview_svg_animation.py"

source "$CONFIG_FILE"

INKSCAPE_PATH="$(require_executable INKSCAPE_BIN)"

resolve_python() {
    local resolved
    if [[ -n "${PYTHON_BIN:-}" ]] && resolved="$(resolve_executable "$PYTHON_BIN" 2>/dev/null)"; then
        printf '%s\n' "$resolved"
        return
    fi

    local bundled_python
    bundled_python="$(dirname "$INKSCAPE_PATH")/python.exe"
    if [[ -f "$bundled_python" ]]; then
        printf '%s\n' "$bundled_python"
        return
    fi

    for candidate in python3 python; do
        if resolved="$(command -v "$candidate" 2>/dev/null)"; then
            printf '%s\n' "$resolved"
            return
        fi
    done
    fail "Python 3 introuvable. Configure PYTHON_BIN dans .btgame-tools.local."
}

PYTHON_PATH="$(resolve_python)"

print_section "Prévisualisation SVG animée"
printf '[OK] Inkscape  : %s\n' "$INKSCAPE_PATH"
printf '[OK] Python    : %s\n' "$PYTHON_PATH"
printf '[OK] Animation : %s\n' "$ANIMATION_REL"

"$PYTHON_PATH" "$SCRIPT_DIR/preview_svg_animation.py" \
    --repo-root "$REPO_ROOT" \
    --animation "$ANIMATION_REL" \
    --inkscape "$INKSCAPE_PATH"
