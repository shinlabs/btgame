#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib.sh"

CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
ANIMATION_NAME="${1:-}"

[[ -n "$ANIMATION_NAME" ]] || fail \
    "Usage : bash scripts/pipeline/start_animation_ideation.sh <nom_animation>"
require_file "$CONFIG_FILE"
require_file "$SCRIPT_DIR/start_animation_ideation.py"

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

print_section "Phase 1 — Idéation Inkscape uniquement"
"$PYTHON_PATH" "$SCRIPT_DIR/start_animation_ideation.py" \
    --repo-root "$REPO_ROOT" \
    --name "$ANIMATION_NAME" \
    --inkscape "$INKSCAPE_PATH"
