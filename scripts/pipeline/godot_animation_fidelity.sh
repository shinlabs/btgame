#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib.sh"

CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
ANIMATION_REL="${1:-}"
EQUIPMENT_MANIFEST_REL="${2:-}"
MANIFEST_REL="assets/characters/stickman_v001/stickman_v001.combat.character.json"
LAB_SCENE="res://scenes/dev/stickman_animation_lab.tscn"
VALIDATOR="res://scripts/pipeline/validate_keyframed_animation.gd"

[[ -n "$ANIMATION_REL" ]] || fail \
    "Usage : bash scripts/pipeline/godot_animation_fidelity.sh <animation.json>"
require_file "$CONFIG_FILE"
require_file "$REPO_ROOT/$ANIMATION_REL"
require_file "$REPO_ROOT/$MANIFEST_REL"
require_file "$SCRIPT_DIR/build_animation_gif.py"
if [[ -n "$EQUIPMENT_MANIFEST_REL" ]]; then
    require_file "$REPO_ROOT/$EQUIPMENT_MANIFEST_REL"
fi

source "$CONFIG_FILE"
INKSCAPE_PATH="$(require_executable INKSCAPE_BIN)"
GODOT_PATH="$(require_executable GODOT_BIN)"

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
METADATA="$(
    "$PYTHON_PATH" -c \
        "import json,sys; d=json.load(open(sys.argv[1],encoding='utf-8')); fps=int(d['fps']); print(f\"{d['name']}|{fps}|{round(float(d['duration_seconds'])*fps)}|{max(round(1000/fps),1)}\")" \
        "$REPO_ROOT/$ANIMATION_REL"
)"
IFS='|' read -r ANIMATION_NAME FPS FRAME_COUNT DURATION_MS <<<"$METADATA"
[[ "$ANIMATION_NAME" =~ ^[a-z][a-z0-9_]*$ ]] \
    || fail "Nom d’animation invalide : $ANIMATION_NAME"

RUN_ROOT="$REPO_ROOT/build/inkscape_character/godot_animation/$ANIMATION_NAME"
FRAME_DIR="$RUN_ROOT/frames"
LOG_DIR="$RUN_ROOT/logs"
case "$FRAME_DIR" in
    "$REPO_ROOT/build/inkscape_character/godot_animation/"*) ;;
    *) fail "Dossier de capture non sûr : $FRAME_DIR" ;;
esac
rm -rf -- "$FRAME_DIR"
mkdir -p "$FRAME_DIR" "$LOG_DIR"
touch "$REPO_ROOT/build/.gdignore"

OUTPUT_REL="assets/generated/characters/stickman_v001/combat/previews/${ANIMATION_NAME}_godot.gif"
CAPTURE_EQUIPMENT_ARGS=()
if [[ -n "$EQUIPMENT_MANIFEST_REL" ]]; then
    OUTPUT_REL="assets/generated/characters/stickman_v001/combat/previews/bow_back/${ANIMATION_NAME}_bow_back_godot.gif"
    CAPTURE_EQUIPMENT_ARGS+=(
        "--equipment-manifest=res://$EQUIPMENT_MANIFEST_REL"
    )
fi

print_section "Phase 3 — Fidélité Godot"
printf '[OK] Animation : %s\n' "$ANIMATION_REL"
printf '[OK] Frames    : %s à %s fps\n' "$FRAME_COUNT" "$FPS"

run_logged \
    "Import des textures dans Godot" \
    "$LOG_DIR/import.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" --import

run_logged \
    "Validation du rig et des keyframes partagées" \
    "$LOG_DIR/validate.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script "$VALIDATOR" \
    -- --animation="res://$ANIMATION_REL"

grep -q "BTGAME_GODOT_KEYFRAMED_ANIMATION_OK" "$LOG_DIR/validate.log" \
    || fail "Le validateur Godot n’a pas émis son marqueur de succès."

run_logged \
    "Capture graphique dans le laboratoire Godot" \
    "$LOG_DIR/capture.log" \
    "$GODOT_PATH" --path "$REPO_ROOT" --rendering-method gl_compatibility \
    --scene "$LAB_SCENE" \
    -- --capture-animation \
    --animation="res://$ANIMATION_REL" \
    --capture-dir="res://build/inkscape_character/godot_animation/$ANIMATION_NAME/frames" \
    --capture-frames="$FRAME_COUNT" \
    "${CAPTURE_EQUIPMENT_ARGS[@]}"

grep -q "BTGAME_GODOT_ANIMATION_CAPTURE_OK" "$LOG_DIR/capture.log" \
    || fail "Le laboratoire Godot n’a pas émis son marqueur de capture."

run_logged \
    "Assemblage du GIF Godot" \
    "$LOG_DIR/gif.log" \
    "$PYTHON_PATH" "$SCRIPT_DIR/build_animation_gif.py" \
    --repo-root "$REPO_ROOT" \
    --manifest "$MANIFEST_REL" \
    --frames "build/inkscape_character/godot_animation/$ANIMATION_NAME/frames" \
    --duration-ms "$DURATION_MS" \
    --output "$OUTPUT_REL"

grep -q "BTGAME_GIF_OK" "$LOG_DIR/gif.log" \
    || fail "L’assemblage du GIF Godot n’a pas émis son marqueur de succès."

echo "BTGAME_GODOT_FIDELITY_OK animation=$ANIMATION_NAME output=$OUTPUT_REL"
