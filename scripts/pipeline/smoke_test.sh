#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib.sh"

CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
MANIFEST_REL="assets/characters/stickman_v001/stickman_v001.combat.character.json"
ANIMATION_REL="assets/characters/stickman_v001/animations/idle_combat.animation.json"
JUMP_ANIMATION_REL="assets/characters/stickman_v001/animations/jump_idle.animation.json"
RUN_JUMP_ANIMATION_REL="assets/characters/stickman_v001/animations/jump_run.animation.json"
NATIVE_LIBRARY_REL="assets/generated/characters/stickman_v001/combat/stickman_v001.animation_library.tres"
CAPTURE_GIF=false
EXPORT_ONLY=false

for argument in "$@"; do
    case "$argument" in
        --capture-gif)
            CAPTURE_GIF=true
            ;;
        --export-only)
            EXPORT_ONLY=true
            ;;
        *)
            fail "Argument inconnu : $argument"
            ;;
    esac
done

RUN_DIR="$REPO_ROOT/build/inkscape_character"
LOG_DIR="$RUN_DIR/logs"
REPORT_FILE="$RUN_DIR/pipeline_report.txt"

require_file "$CONFIG_FILE"
require_file "$REPO_ROOT/$MANIFEST_REL"
require_file "$REPO_ROOT/$ANIMATION_REL"
require_file "$REPO_ROOT/$JUMP_ANIMATION_REL"
require_file "$REPO_ROOT/$RUN_JUMP_ANIMATION_REL"
require_file "$SCRIPT_DIR/export_inkscape_character.py"
require_file "$SCRIPT_DIR/build_godot_animation_library.gd"

source "$CONFIG_FILE"

print_section "Préparation"
rm -rf "$RUN_DIR"
mkdir -p "$LOG_DIR"
touch "$REPO_ROOT/build/.gdignore"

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

print_section "Étape 1/3 — Source idle Inkscape"
run_logged \
    "Export des quinze pièces de la pose idle validée" \
    "$LOG_DIR/inkscape_export.log" \
    "$PYTHON_PATH" "$SCRIPT_DIR/export_inkscape_character.py" \
    --repo-root "$REPO_ROOT" \
    --manifest "$MANIFEST_REL" \
    --inkscape "$INKSCAPE_PATH"

grep -q "BTGAME_INKSCAPE_EXPORT_OK" "$LOG_DIR/inkscape_export.log" \
    || fail "L’export Inkscape n’a pas émis son marqueur de succès."

if [[ "$EXPORT_ONLY" == true ]]; then
    echo "BTGAME_IDLE_SOURCE_EXPORT_OK manifest=$MANIFEST_REL"
    exit 0
fi

print_section "Étape 2/3 — Import et rig idle"
run_logged \
    "Import des textures dans Godot" \
    "$LOG_DIR/godot_import.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" --import

run_logged \
    "Validation des keyframes idle partagées" \
    "$LOG_DIR/godot_keyframes.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_keyframed_animation.gd \
    -- --animation="res://$ANIMATION_REL"

grep -q "BTGAME_GODOT_KEYFRAMED_ANIMATION_OK" "$LOG_DIR/godot_keyframes.log" \
    || fail "Le rig idle n’a pas émis son marqueur de succès."

run_logged \
    "Validation des keyframes jump_idle partagées" \
    "$LOG_DIR/godot_jump_keyframes.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_keyframed_animation.gd \
    -- --animation="res://$JUMP_ANIMATION_REL"

grep -q "BTGAME_GODOT_KEYFRAMED_ANIMATION_OK" "$LOG_DIR/godot_jump_keyframes.log" \
    || fail "Le rig jump_idle n’a pas émis son marqueur de succès."

run_logged \
    "Validation des keyframes jump_run partagées" \
    "$LOG_DIR/godot_run_jump_keyframes.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_keyframed_animation.gd \
    -- --animation="res://$RUN_JUMP_ANIMATION_REL"

grep -q "BTGAME_GODOT_KEYFRAMED_ANIMATION_OK" \
    "$LOG_DIR/godot_run_jump_keyframes.log" \
    || fail "Le rig jump_run n’a pas émis son marqueur de succès."

print_section "Étape 3/3 — Personnage de production"
run_logged \
    "Conversion des JSON approuvés en AnimationLibrary Godot" \
    "$LOG_DIR/godot_animation_library.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/build_godot_animation_library.gd \
    -- --manifest="res://$MANIFEST_REL" --output="res://$NATIVE_LIBRARY_REL"

grep -q "BTGAME_GODOT_ANIMATION_LIBRARY_OK" "$LOG_DIR/godot_animation_library.log" \
    || fail "La bibliothèque d’animations native n’a pas émis son marqueur de succès."

run_logged \
    "Comparaison JSON et AnimationPlayer sur chaque pose source" \
    "$LOG_DIR/godot_native_animation_fidelity.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_native_animation_fidelity.gd

grep -q "BTGAME_NATIVE_ANIMATION_FIDELITY_OK" \
    "$LOG_DIR/godot_native_animation_fidelity.log" \
    || fail "La conversion native diverge des keyframes approuvées."

run_logged \
    "Validation idle, déplacements et sauts idle/course animés" \
    "$LOG_DIR/godot_production_idle.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_production_idle.gd

grep -q "BTGAME_PRODUCTION_IDLE_OK" "$LOG_DIR/godot_production_idle.log" \
    || fail "Le personnage de production n’a pas émis son marqueur de succès."

run_logged \
    "Validation des profils et scènes séparés joueur/ennemi" \
    "$LOG_DIR/godot_actor_profiles.log" \
    "$GODOT_PATH" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_actor_profiles.gd

grep -q "BTGAME_ACTOR_PROFILES_OK" "$LOG_DIR/godot_actor_profiles.log" \
    || fail "La séparation joueur/ennemi n’a pas émis son marqueur de succès."

GIF_STATUS="non demandé"
if [[ "$CAPTURE_GIF" == true ]]; then
    "$SCRIPT_DIR/godot_animation_fidelity.sh" "$ANIMATION_REL"
    GIF_STATUS="OK"
fi

{
    echo "BTGame — pipeline idle Inkscape vers production"
    echo "Manifeste : $MANIFEST_REL"
    echo
    echo "Résultats :"
    echo "  Export Inkscape CLI      : OK"
    echo "  Rig idle partagé         : OK"
    echo "  AnimationLibrary native  : OK"
    echo "  Fidélité JSON → native   : OK"
    echo "  Renderer production      : OK"
    echo "  Déplacements gauche/droite: OK"
    echo "  Saut depuis idle animé   : OK"
    echo "  Saut depuis course animé : OK"
    echo "  Profils joueur/ennemi    : OK, séparés"
    echo "  GIF de fidélité          : $GIF_STATUS"
    echo
    echo "STATUT : SUCCÈS"
} >"$REPORT_FILE"

print_section "Résultat"
cat "$REPORT_FILE"
echo
echo "2D IDLE PRODUCTION PIPELINE PASSED"
