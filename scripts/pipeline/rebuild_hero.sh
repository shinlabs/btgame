#!/usr/bin/env bash
# Rebuilds the hero cut-out after editing hero_v001.joints.json:
# parts + rig + bone positions in the hero scenes + native AnimationLibrary
# (with the ground-contact lift).
# Usage (from anywhere): bash scripts/pipeline/rebuild_hero.sh
set -euo pipefail
PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
GODOT="${GODOT_BIN:-$PROJECT_DIR/../Godot_v4.7.1-stable_win64.exe/Godot_v4.7.1-stable_win64_console.exe}"
VENV="$PROJECT_DIR/.venv"

[[ -f "$GODOT" ]] || { echo "Godot introuvable : $GODOT (définis GODOT_BIN)" >&2; exit 1; }

if [[ -x "$VENV/Scripts/python" ]]; then
    PYTHON="$VENV/Scripts/python"
elif [[ -x "$VENV/bin/python" ]]; then
    PYTHON="$VENV/bin/python"
else
    echo "Création de l'environnement Python (.venv) avec Pillow…"
    python -m venv "$VENV"
    PYTHON="$VENV/Scripts/python"
    [[ -x "$PYTHON" ]] || PYTHON="$VENV/bin/python"
    "$PYTHON" -m pip install -q pillow
fi

BUILD_OUTPUT="$("$PYTHON" "$PROJECT_DIR/scripts/pipeline/build_hero_cutout.py")"
printf '%s\n' "$BUILD_OUTPUT" | grep -E "BTGAME|rig_position|ATTENTION"
if printf '%s\n' "$BUILD_OUTPUT" | grep -qE "BTGAME_HERO_PARTS_CHANGED=.+"; then
    echo "Pièces modifiées : réimport des textures dans Godot…"
    "$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1 || true
    # Hero art is drawn far larger than it is displayed: sample it with mipmaps.
    if grep -lq "^mipmaps/generate=false" "$PROJECT_DIR"/assets/generated/characters/hero_v001/combat/*/*.png.import 2>/dev/null; then
        sed -i 's/^mipmaps\/generate=false/mipmaps\/generate=true/' "$PROJECT_DIR"/assets/generated/characters/hero_v001/combat/*/*.png.import
        "$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1 || true
    fi
fi
# Runs a Godot pipeline step, shows its summary lines, and stops the rebuild
# when its success marker is missing (a script error must not pass silently).
run_godot_step() {
    local success_marker="$1"
    shift
    local output
    output="$("$GODOT" --headless --path "$PROJECT_DIR" "$@" 2>&1 || true)"
    printf '%s\n' "$output" | grep -E "BTGAME|ERROR" || true
    if ! printf '%s\n' "$output" | grep -q "$success_marker"; then
        echo "ÉCHEC : $success_marker absent, reconstruction interrompue." >&2
        exit 1
    fi
}

run_godot_step BTGAME_GODOT_ANIMATION_LIBRARY_OK \
    --script res://scripts/pipeline/build_godot_animation_library.gd -- \
    --manifest=res://assets/characters/hero_v001/hero_v001.combat.character.json \
    --output=res://assets/generated/characters/hero_v001/combat/hero_v001.animation_library.tres
# Keeps the feet on the floor (bent knee / planted foot) after retargeting.
run_godot_step BTGAME_GROUND_CONTACT_OK \
    --script res://scripts/pipeline/apply_hero_ground_contact.gd
echo "Terminé. Si l’aperçu live est ouvert, il se recharge tout seul."
