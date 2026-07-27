#!/usr/bin/env bash
set -Eeuo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd -- "$SCRIPT_DIR/../.." && pwd)"

source "$SCRIPT_DIR/lib.sh"

CONFIG_FILE="$REPO_ROOT/.btgame-tools.local"
SVG_SOURCE="$SCRIPT_DIR/fixtures/smoke_source.svg"
BLENDER_SCRIPT="$REPO_ROOT/scripts/blender/smoke_test.py"
GODOT_TEMPLATE_DIR="$REPO_ROOT/scripts/godot/smoke_project"

RUN_DIR="$REPO_ROOT/build/pipeline_smoke"
LOG_DIR="$RUN_DIR/logs"
BLENDER_OUT="$RUN_DIR/blender"
GODOT_PROJECT="$RUN_DIR/godot_project"
REPORT_FILE="$RUN_DIR/pipeline_smoke_report.txt"

require_file "$CONFIG_FILE"
require_file "$SVG_SOURCE"
require_file "$BLENDER_SCRIPT"
require_file "$GODOT_TEMPLATE_DIR/project.godot"
require_file "$GODOT_TEMPLATE_DIR/smoke_test.gd"

source "$CONFIG_FILE"

print_section "Préparation"
rm -rf "$RUN_DIR"
mkdir -p "$LOG_DIR" "$BLENDER_OUT" "$GODOT_PROJECT/generated"

INKSCAPE_PATH="$(require_executable INKSCAPE_BIN)"
BLENDER_PATH="$(require_executable BLENDER_BIN)"
GODOT_PATH="$(require_executable GODOT_BIN)"
GIT_PATH="$(require_executable GIT_BIN)"

printf '[OK] Inkscape : %s\n' "$INKSCAPE_PATH"
printf '[OK] Blender  : %s\n' "$BLENDER_PATH"
printf '[OK] Godot    : %s\n' "$GODOT_PATH"
printf '[OK] Git      : %s\n' "$GIT_PATH"

{
    echo "BTGame — rapport du smoke test"
    echo "Date UTC : $(date -u '+%Y-%m-%dT%H:%M:%SZ')"
    echo "Dépôt : $REPO_ROOT"
    echo
    echo "Exécutables :"
    echo "  Inkscape : $INKSCAPE_PATH"
    echo "  Blender  : $BLENDER_PATH"
    echo "  Godot    : $GODOT_PATH"
    echo "  Git      : $GIT_PATH"
    echo
} >"$REPORT_FILE"

print_section "Versions"
"$INKSCAPE_BIN" --version | tee "$LOG_DIR/inkscape_version.log"
"$BLENDER_BIN" --version | head -n 1 | tee "$LOG_DIR/blender_version.log"
"$GODOT_BIN" --version | tee "$LOG_DIR/godot_version.log"
"$GIT_BIN" --version | tee "$LOG_DIR/git_version.log"

print_section "Étape 1/3 — Inkscape"
INKSCAPE_PNG="$RUN_DIR/inkscape_smoke.png"

run_logged     "Export SVG vers PNG"     "$LOG_DIR/inkscape_export.log"     "$INKSCAPE_BIN"     --export-filename="$INKSCAPE_PNG"     --export-width=512     --export-height=512     "$SVG_SOURCE"

require_nonempty_file "$INKSCAPE_PNG"

print_section "Étape 2/3 — Blender"
run_logged     "Création scène, sauvegarde Blend, rendu et export GLB"     "$LOG_DIR/blender.log"     "$BLENDER_BIN"     --background     --factory-startup     --python-exit-code 20     --python "$BLENDER_SCRIPT"     --     --input-svg "$SVG_SOURCE"     --output-dir "$BLENDER_OUT"

BLEND_FILE="$BLENDER_OUT/pipeline_smoke.blend"
BLENDER_PREVIEW="$BLENDER_OUT/pipeline_smoke_preview.png"
GLB_FILE="$BLENDER_OUT/pipeline_smoke.glb"
METADATA_FILE="$BLENDER_OUT/pipeline_smoke_metadata.json"

require_nonempty_file "$BLEND_FILE"
require_nonempty_file "$BLENDER_PREVIEW"
require_nonempty_file "$GLB_FILE"
require_nonempty_file "$METADATA_FILE"

grep -q "BTGAME_BLENDER_SMOKE_OK" "$LOG_DIR/blender.log"     || fail "Blender n'a pas émis son marqueur de succès."

print_section "Étape 3/3 — Godot"
cp "$GODOT_TEMPLATE_DIR/project.godot" "$GODOT_PROJECT/project.godot"
cp "$GODOT_TEMPLATE_DIR/smoke_test.gd" "$GODOT_PROJECT/smoke_test.gd"
cp "$GLB_FILE" "$GODOT_PROJECT/generated/pipeline_smoke.glb"

run_logged     "Import Godot headless"     "$LOG_DIR/godot_import.log"     "$GODOT_BIN"     --headless     --path "$GODOT_PROJECT"     --import

run_logged     "Chargement et instanciation du GLB"     "$LOG_DIR/godot_load.log"     "$GODOT_BIN"     --headless     --path "$GODOT_PROJECT"     --script res://smoke_test.gd

grep -q "BTGAME_GODOT_SMOKE_OK" "$LOG_DIR/godot_load.log"     || fail "Godot n'a pas émis son marqueur de succès."

{
    echo "Résultats :"
    echo "  Inkscape export PNG : OK"
    echo "  Blender .blend      : OK"
    echo "  Blender aperçu PNG  : OK"
    echo "  Blender export GLB  : OK"
    echo "  Godot import GLB    : OK"
    echo "  Godot instance GLB  : OK"
    echo
    echo "STATUT : SUCCÈS"
} >>"$REPORT_FILE"

print_section "Résultat"
cat "$REPORT_FILE"

echo
echo "SMOKE TEST PASSED"
echo "Rapport : $REPORT_FILE"
