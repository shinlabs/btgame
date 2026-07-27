#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib.sh"

CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
DEFAULT_MANIFEST="assets/characters/stickman_v001/stickman_v001.character.json"
MANIFEST_REL="$DEFAULT_MANIFEST"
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
        *.json)
            MANIFEST_REL="$argument"
            ;;
        *)
            fail "Argument inconnu : $argument"
            ;;
    esac
done

RUN_DIR="$REPO_ROOT/build/inkscape_character"
LOG_DIR="$RUN_DIR/logs"
FRAME_DIR="$RUN_DIR/gif_frames"
REPORT_FILE="$RUN_DIR/pipeline_report.txt"

require_file "$CONFIG_FILE"
require_file "$REPO_ROOT/$MANIFEST_REL"
require_file "$SCRIPT_DIR/export_inkscape_character.py"
require_file "$SCRIPT_DIR/build_animation_gif.py"
require_file "$SCRIPT_DIR/validate_inkscape_character.gd"

source "$CONFIG_FILE"

print_section "Préparation"
rm -rf "$RUN_DIR"
mkdir -p "$LOG_DIR" "$FRAME_DIR"
# Godot must never scan temporary captures or obsolete nested smoke projects.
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

printf '[OK] Inkscape : %s\n' "$INKSCAPE_PATH"
printf '[OK] Godot    : %s\n' "$GODOT_PATH"
printf '[OK] Python   : %s\n' "$PYTHON_PATH"
printf '[OK] Manifeste: %s\n' "$MANIFEST_REL"

run_logged \
    "Vérification de Pillow" \
    "$LOG_DIR/python_pillow.log" \
    "$PYTHON_PATH" -c "from PIL import Image; print('Pillow disponible')"

print_section "Étape 1/3 — Export Inkscape CLI"
run_logged \
    "Export de la source et des pièces 2D" \
    "$LOG_DIR/inkscape_export.log" \
    "$PYTHON_PATH" "$SCRIPT_DIR/export_inkscape_character.py" \
    --repo-root "$REPO_ROOT" \
    --manifest "$MANIFEST_REL" \
    --inkscape "$INKSCAPE_PATH"

grep -q "BTGAME_INKSCAPE_EXPORT_OK" "$LOG_DIR/inkscape_export.log" \
    || fail "L’export Inkscape n’a pas émis son marqueur de succès."

if [[ "$EXPORT_ONLY" == true ]]; then
    {
        echo "BTGame — rapport de prévisualisation Inkscape"
        echo "Date UTC : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
        echo "Manifeste : $MANIFEST_REL"
        echo
        echo "Résultats :"
        echo "  Validation des IDs       : OK"
        echo "  Aperçu de la source      : OK"
        echo "  Textures par pièce       : OK"
        echo
        echo "STATUT : SOURCE À VALIDER"
    } >"$REPORT_FILE"
    print_section "Résultat"
    cat "$REPORT_FILE"
    echo
    echo "2D SOURCE EXPORT PASSED"
    exit 0
fi

print_section "Étape 2/3 — Import Godot"
run_logged \
    "Import des textures 2D dans Godot" \
    "$LOG_DIR/godot_import.log" \
    "$GODOT_BIN" --headless --path "$REPO_ROOT" --import

print_section "Étape 3/3 — Skeleton2D et animation"
run_logged \
    "Instanciation du rig cut-out et animation walk ralentie" \
    "$LOG_DIR/godot_validate.log" \
    "$GODOT_BIN" --headless --path "$REPO_ROOT" \
    --script res://scripts/pipeline/validate_inkscape_character.gd \
    -- --manifest="res://$MANIFEST_REL"

grep -q "BTGAME_GODOT_2D_OK" "$LOG_DIR/godot_validate.log" \
    || fail "Godot n’a pas émis son marqueur de succès 2D."

GIF_STATUS="non demandé"
if [[ "$CAPTURE_GIF" == true ]]; then
    print_section "Aperçu animé"
    run_logged \
        "Capture déterministe de l’animation walk dans Godot" \
        "$LOG_DIR/godot_capture.log" \
        "$GODOT_BIN" --path "$REPO_ROOT" --rendering-method gl_compatibility \
        --scene res://scenes/dev/inkscape_character_lab.tscn \
        -- --capture-inkscape-gif \
        --manifest="res://$MANIFEST_REL" \
        --capture-dir=res://build/inkscape_character/gif_frames \
        --capture-frames=24

    grep -q "BTGAME_GODOT_CAPTURE_OK" "$LOG_DIR/godot_capture.log" \
        || fail "Godot n’a pas émis son marqueur de capture."

    run_logged \
        "Assemblage du GIF" \
        "$LOG_DIR/gif.log" \
        "$PYTHON_PATH" "$SCRIPT_DIR/build_animation_gif.py" \
        --repo-root "$REPO_ROOT" \
        --manifest "$MANIFEST_REL" \
        --frames "build/inkscape_character/gif_frames"

    grep -q "BTGAME_GIF_OK" "$LOG_DIR/gif.log" \
        || fail "Le générateur de GIF n’a pas émis son marqueur de succès."
    GIF_STATUS="OK"
fi

{
    echo "BTGame — rapport de la pipeline Inkscape vers Godot 2D"
    echo "Date UTC : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    echo "Manifeste : $MANIFEST_REL"
    echo
    echo "Résultats :"
    echo "  Export Inkscape CLI      : OK"
    echo "  Textures par pièce       : OK"
    echo "  Import Godot             : OK"
    echo "  Skeleton2D instancié     : OK"
    echo "  Animation walk à x0.1    : OK"
    echo "  GIF de revue             : $GIF_STATUS"
    echo
    echo "STATUT : SUCCÈS"
} >"$REPORT_FILE"

print_section "Résultat"
cat "$REPORT_FILE"
echo
echo "2D PIPELINE PASSED"
echo "Rapport : $REPORT_FILE"
