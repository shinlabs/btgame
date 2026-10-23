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
printf '%s
' "$BUILD_OUTPUT" | grep -E "BTGAME|rig_position"
if printf '%s
' "$BUILD_OUTPUT" | grep -qE "BTGAME_HERO_PARTS_CHANGED=.+"; then
    echo "Pièces modifiées : réimport des textures dans Godot…"
    "$GODOT" --headless --path "$PROJECT_DIR" --import >/dev/null 2>&1 || true
fi
"$GODOT" --headless --path "$PROJECT_DIR" --script res://scripts/pipeline/build_godot_animation_library.gd -- \
    --manifest=res://assets/characters/hero_v001/hero_v001.combat.character.json \
    --output=res://assets/generated/characters/hero_v001/combat/hero_v001.animation_library.tres \
    2>&1 | grep -E "BTGAME|ERROR" || true
# Longer hero legs push extended feet below the floor: lift the body per frame.
"$GODOT" --headless --path "$PROJECT_DIR" --script res://scripts/pipeline/apply_hero_ground_contact.gd     2>&1 | grep -E "BTGAME|ERROR" || true
echo "Terminé. Si l’aperçu live est ouvert, il se recharge tout seul."
