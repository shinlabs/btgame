#!/usr/bin/env python3
"""Construit le rig cut-out du héros à partir des PNG détourés.

Les angles de repos (pose idle approuvée) viennent du rig stickman de
référence ; les longueurs d’os viennent des articulations mesurées dans l’art
(`hero_v001.joints.json`). Une seule échelle globale ramène le personnage à la
hauteur de référence, sans étirement par membre.

Sorties :
- `<generated_root>/parts/*.png` (pièces copiées, avant-bras découpés au poignet) ;
- `assets/characters/hero_v001/hero_v001.preview_rig.json` ;
- `assets/characters/hero_v001/hero_v001.combat.character.json` ;
- positions de repos des `Bone2D` et du `Skeleton2D` dans les scènes de
  `HERO_SCENES` (seuls ces nœuds sont modifiés).
"""

from __future__ import annotations

import json
import math
import re
import shutil
import sys
from pathlib import Path

from PIL import Image

PROJECT_ROOT = Path(__file__).resolve().parents[2]
JOINTS_PATH = PROJECT_ROOT / "assets/characters/hero_v001/hero_v001.joints.json"
RIG_OUTPUT = "assets/characters/hero_v001/hero_v001.preview_rig.json"
MANIFEST_OUTPUT = "assets/characters/hero_v001/hero_v001.combat.character.json"
HERO_EXCLUDED_ANIMATIONS = {"draw_sword"}
# Upper-body clips played by HeroArsenal over the locomotion clips.
HERO_EXTRA_ANIMATIONS = {
    "aim_energy": "assets/characters/hero_v001/animations/aim_energy.animation.json",
    "sword_slash": "assets/characters/hero_v001/animations/sword_slash.animation.json",
}
HERO_SCENES = (
    "scenes/player/character_visual.tscn",
    "scenes/dev/keyframed_character_visual.tscn",
)
STICKMAN_MANIFEST = (
    "assets/characters/stickman_v001/stickman_v001.combat.character.json"
)

# Os de chaîne : os → os enfant dont le pivot donne la direction de repos.
CHAINS = {
    "LegNearUpper": "LegNearLower",
    "LegNearLower": "FootNear",
    "LegFarUpper": "LegFarLower",
    "LegFarLower": "FootFar",
    "ArmNearUpper": "ArmNearFore",
    "ArmNearFore": "HandNear",
    "ArmFarUpper": "ArmFarFore",
    "ArmFarFore": "HandFar",
}


def vec(value) -> tuple[float, float]:
    return float(value[0]), float(value[1])


def sub(a, b):
    return a[0] - b[0], a[1] - b[1]


def add(a, b):
    return a[0] + b[0], a[1] + b[1]


def mul(a, k: float):
    return a[0] * k, a[1] * k


def length(a) -> float:
    return math.hypot(a[0], a[1])


def angle(a) -> float:
    return math.atan2(a[1], a[0])


def rotate(a, radians: float):
    c, s = math.cos(radians), math.sin(radians)
    return a[0] * c - a[1] * s, a[0] * s + a[1] * c


def load_json(relative: str | Path) -> dict:
    path = PROJECT_ROOT / relative if not Path(relative).is_absolute() else Path(relative)
    return json.loads(path.read_text(encoding="utf-8"))


def write_json(relative: str, data: dict) -> None:
    path = PROJECT_ROOT / relative
    path.write_text(
        json.dumps(data, indent=2, ensure_ascii=False) + "\n",
        encoding="utf-8",
        newline="\n",
    )


def split_forearm(source: Image.Image, elbow, wrist, overlap: float):
    """Découpe perpendiculairement à l’axe coude→poignet."""
    axis = sub(wrist, elbow)
    axis = mul(axis, 1.0 / length(axis))
    fore = source.copy()
    hand = source.copy()
    fore_px = fore.load()
    hand_px = hand.load()
    for y in range(source.height):
        for x in range(source.width):
            distance = (x + 0.5 - wrist[0]) * axis[0] + (y + 0.5 - wrist[1]) * axis[1]
            if distance > overlap:
                r, g, b, _ = fore_px[x, y]
                fore_px[x, y] = (r, g, b, 0)
            if distance < 0.0:
                r, g, b, _ = hand_px[x, y]
                hand_px[x, y] = (r, g, b, 0)
    return fore, hand


def solve(joints: dict, reference: dict, scale: float) -> dict:
    """Retourne pivots d’os (unités rig) et transformations de pièces."""
    ref_bones = {bone["name"]: bone for bone in reference["bones"]}
    ref_pivot = {name: vec(bone["pivot"]) for name, bone in ref_bones.items()}
    parts = joints["parts"]
    pivots: dict[str, tuple[float, float]] = {}
    ends: dict[str, tuple[float, float]] = {}
    sprites: dict[str, dict] = {}

    root = ref_pivot["Root"]
    pivots["Root"] = root
    pivots["Spine"] = root

    torso = parts["Torso"]
    hip = vec(torso["hip"])
    ref_spine = sub(ref_pivot["Head"], ref_pivot["Spine"])
    spine_rotation = angle(ref_spine) - angle(sub(vec(torso["neck"]), hip))

    def torso_point(key: str):
        return add(root, mul(rotate(sub(vec(torso[key]), hip), spine_rotation), scale))

    pivots["Head"] = torso_point("neck")
    pivots["ArmNearUpper"] = torso_point("shoulder_near")
    pivots["ArmFarUpper"] = torso_point("shoulder_far")
    pivots["LegNearUpper"] = torso_point("hip_near")
    pivots["LegFarUpper"] = torso_point("hip_far")
    sprites["Torso"] = {
        "bone": "Spine",
        "file": torso["file"],
        "pivot": hip,
        "rotation": spine_rotation,
    }

    head = parts["Head"]
    head_rotation = math.radians(float(head.get("rotation_degrees", 0.0)))
    ends["Head"] = add(
        pivots["Head"],
        mul(rotate(sub(vec(head["crown"]), vec(head["neck"])), head_rotation), scale),
    )
    sprites["Head"] = {
        "bone": "Head",
        "file": head["file"],
        "pivot": vec(head["neck"]),
        "rotation": head_rotation,
    }

    # Ordre parent → enfant pour que chaque pivot soit connu avant usage.
    order = [
        "LegNearUpper", "LegNearLower", "FootNear",
        "LegFarUpper", "LegFarLower", "FootFar",
        "ArmNearUpper", "ArmNearFore",
        "ArmFarUpper", "ArmFarFore",
    ]
    for name in order:
        part = parts[name]
        start, end = vec(part["start"]), vec(part["end"])
        art_vector = sub(end, start)
        if part.get("keep_upright", False):
            rotation = 0.0
            ends[name] = add(pivots[name], mul(art_vector, scale))
        else:
            child = CHAINS[name]
            ref_direction = sub(ref_pivot[child], ref_pivot[name])
            rotation = angle(ref_direction) - angle(art_vector)
            pivots[child] = add(
                pivots[name],
                mul(ref_direction, scale * length(art_vector) / length(ref_direction)),
            )
        sprites[name] = {
            "bone": name,
            "file": part["file"],
            "pivot": start,
            "rotation": rotation,
        }
        split = part.get("split_hand")
        if split:
            hand_name = split["part"]
            sprites[name]["file"] = f"{name}.png"
            sprites[hand_name] = {
                "bone": hand_name,
                "file": f"{hand_name}.png",
                "pivot": end,
                "rotation": rotation,
            }
            ends[hand_name] = add(
                pivots[hand_name],
                mul(rotate(sub(vec(split["hand_end"]), end), rotation), scale),
            )

    return {"pivots": pivots, "ends": ends, "sprites": sprites}


def bounds(solution: dict, joints: dict, reference: dict, scale: float, images: dict):
    ref_bones = {bone["name"]: bone for bone in reference["bones"]}
    min_x = min_y = math.inf
    max_x = max_y = -math.inf
    for name, sprite in solution["sprites"].items():
        image = images[sprite["file"]]
        box = image.getchannel("A").getbbox()
        if box is None:
            continue
        origin = solution["pivots"][sprite["bone"]]
        for corner in ((box[0], box[1]), (box[2], box[1]), (box[0], box[3]), (box[2], box[3])):
            local = mul(rotate(sub(corner, sprite["pivot"]), sprite["rotation"]), scale)
            x, y = add(origin, local)
            min_x, max_x = min(min_x, x), max(max_x, x)
            min_y, max_y = min(min_y, y), max(max_y, y)
    return min_x, min_y, max_x, max_y


def main() -> int:
    joints = load_json(JOINTS_PATH)
    reference = load_json(joints["reference_rig"])
    source_root = PROJECT_ROOT / joints["source_root"]
    generated_root = PROJECT_ROOT / joints["generated_root"]
    parts_dir = generated_root / "parts"
    parts_dir.mkdir(parents=True, exist_ok=True)

    images: dict[str, Image.Image] = {}
    for name, part in joints["parts"].items():
        image = Image.open(source_root / part["file"]).convert("RGBA")
        split = part.get("split_hand")
        if split:
            fore, hand = split_forearm(
                image, vec(part["start"]), vec(part["end"]), float(split["overlap"])
            )
            images[f"{name}.png"] = fore
            images[f"{split['part']}.png"] = hand
        else:
            images[part["file"]] = image

    # Hauteur linéaire en l’échelle : on résout à 1, puis on normalise.
    unit = solve(joints, reference, 1.0)
    _, top, _, sole = bounds(unit, joints, reference, 1.0, images)
    scale = float(joints["target_idle_height"]) / (sole - top)
    solution = solve(joints, reference, scale)
    min_x, top, max_x, sole = bounds(solution, joints, reference, scale, images)

    changed_parts = []
    for file_name, image in images.items():
        target = parts_dir / file_name
        if target.exists():
            with Image.open(target) as existing:
                if existing.convert("RGBA").tobytes() == image.tobytes():
                    continue
        image.save(target)
        changed_parts.append(file_name)

    pivots = solution["pivots"]
    rig = {
        "schema_version": 1,
        "name": "hero_v001_preview_rig",
        "source_joints": str(JOINTS_PATH.relative_to(PROJECT_ROOT)).replace("\\", "/"),
        "derived_from": joints["reference_rig"],
        "canvas": reference["canvas"],
        "attachments": reference["attachments"],
        "bones": [],
    }
    for bone in reference["bones"]:
        name = bone["name"]
        part_ids = [f"POSE_{name if name not in ('Root', 'Spine') else 'Torso'}"]
        if name == "Root":
            part_ids = []
        rig["bones"].append({
            "name": name,
            "parent": bone["parent"],
            "godot_bone": bone["godot_bone"],
            "pivot": [round(pivots[name][0], 2), round(pivots[name][1], 2)],
            "parts": part_ids,
        })
    write_json(RIG_OUTPUT, rig)

    ref_godot = {bone["name"]: bone["godot_bone"] for bone in reference["bones"]}
    stickman = load_json(STICKMAN_MANIFEST)
    manifest = {
        "schema_version": 1,
        "name": "hero_v001_combat",
        "display_name": "Héros v001 — Combat",
        "source_joints": rig["source_joints"],
        "generated_root": joints["generated_root"],
        "rig": RIG_OUTPUT,
        "texture_scale": round(scale, 6),
        "texture_filter": "linear_mipmaps",
        # The hero fights with its bionic forearm: no sword or bow clips.
        "animations": {
            **{
                alias: path
                for alias, path in stickman["animations"].items()
                if alias not in HERO_EXCLUDED_ANIMATIONS
            },
            **HERO_EXTRA_ANIMATIONS,
        },
        "parts": [],
    }
    z_order = joints["z_index"]
    for name in sorted(solution["sprites"], key=lambda n: (z_order[n], n)):
        sprite = solution["sprites"][name]
        manifest["parts"].append({
            "id": f"POSE_{name}",
            "file": sprite["file"],
            "bone": ref_godot[sprite["bone"]],
            "pivot": [round(sprite["pivot"][0], 2), round(sprite["pivot"][1], 2)],
            "rotation_degrees": round(math.degrees(sprite["rotation"]), 3),
            "z_index": z_order[name],
        })
    manifest["weapons"] = build_weapons(
        joints, source_root, generated_root, pivots, ref_godot, changed_parts
    )
    write_json(MANIFEST_OUTPUT, manifest)

    root = pivots["Root"]
    rig_position = (round(root[0] - (min_x + max_x) / 2.0, 1), round(root[1] - sole, 1))
    # Same rounded pivots as the rig JSON, so scene rests match the library.
    rounded = {bone["name"]: vec(bone["pivot"]) for bone in rig["bones"]}
    node_positions = {}
    for bone in reference["bones"]:
        parent = bone["parent"]
        node_positions["Rig/" + bone["godot_bone"]] = (
            sub(rounded[bone["name"]], rounded[parent]) if parent else (0.0, 0.0)
        )
    for name, end in solution["ends"].items():
        node_positions["Rig/%s/End" % ref_godot[name]] = sub(end, pivots[name])
    for scene in HERO_SCENES:
        patch_scene(scene, node_positions, rig_position)

    print("BTGAME_HERO_CUTOUT_OK scale=%.5f" % scale)
    if not manifest["weapons"]:
        print("ATTENTION : aucune arme dans joints.json (section \"weapons\") : "
              "le héros n’aura ni épée ni boule d’énergie.")
    # rebuild_hero.sh re-imports textures in Godot only when this is non-empty.
    print("BTGAME_HERO_PARTS_CHANGED=%s" % ",".join(changed_parts))
    print("bbox x=[%.1f, %.1f] y=[%.1f, %.1f] height=%.1f" % (min_x, max_x, top, sole, sole - top))
    print("rig_position=(%.1f, %.1f) scenes=%s" % (*rig_position, ",".join(HERO_SCENES)))
    for name in [b["name"] for b in reference["bones"]]:
        print("  %-13s pivot=(%.1f, %.1f) local=(%.1f, %.1f)" % (
            name, pivots[name][0], pivots[name][1],
            *(sub(pivots[name], pivots[ref_bones_parent(reference, name)]) if ref_bones_parent(reference, name) else (0.0, 0.0)),
        ))
    for name, end in solution["ends"].items():
        print("  End %-9s local=(%.1f, %.1f)" % (name, *sub(end, pivots[name])))
    return 0


def build_weapons(joints, source_root, generated_root, pivots, ref_godot, changed_parts):
    """Copie les PNG d’armes et calcule leur placement pour HeroArsenal.

    - `EnergySword` : lame de poignet. Sa base est posée au poignet avant
      (os HandNear) et son axe base→pointe suit l’avant-bras au repos.
    - `EnergyBall` : projectile. `travel_rotation_degrees` oriente la partie
      `head` vers l’avant quand la boule part vers +x.
    """
    weapons_dir = generated_root / "weapons"
    weapons_dir.mkdir(parents=True, exist_ok=True)
    result = {}
    for name, weapon in joints.get("weapons", {}).items():
        image = Image.open(source_root / weapon["file"]).convert("RGBA")
        file_name = f"{name}.png"
        target = weapons_dir / file_name
        unchanged = False
        if target.exists():
            with Image.open(target) as existing:
                unchanged = existing.convert("RGBA").tobytes() == image.tobytes()
        if not unchanged:
            image.save(target)
            changed_parts.append(f"weapons/{file_name}")
        entry = {"file": f"weapons/{file_name}", "scale": float(weapon.get("scale", 1.0))}
        if "base" in weapon:
            base, tip = vec(weapon["base"]), vec(weapon["tip"])
            forearm = sub(pivots["HandNear"], pivots["ArmNearFore"])
            entry.update({
                "bone": ref_godot["HandNear"],
                "pivot": [round(base[0], 2), round(base[1], 2)],
                "rotation_degrees": round(
                    math.degrees(angle(forearm) - angle(sub(tip, base))), 3
                ),
                "deploy_seconds": float(weapon.get("deploy_seconds", 0.12)),
            })
        else:
            head, tail = vec(weapon["head"]), vec(weapon["tail"])
            entry.update({
                "muzzle": ref_godot["HandNear"] + "/End",
                "pivot": [round(head[0], 2), round(head[1], 2)],
                "travel_rotation_degrees": round(-math.degrees(angle(sub(head, tail))), 3),
                "radius": round(float(weapon.get("radius", image.width / 2.0)), 2),
                "speed": float(weapon.get("speed", 700.0)),
                "range": float(weapon.get("range", 900.0)),
                "cooldown_seconds": float(weapon.get("cooldown_seconds", 0.25)),
            })
        result[name] = entry
    return result


def format_number(value: float) -> str:
    return "%g" % round(value, 2)


def patch_scene(relative: str, node_positions: dict, rig_position) -> None:
    """Réécrit `position`/`rest` des os et la position du Skeleton2D `Rig`."""
    path = PROJECT_ROOT / relative
    lines = path.read_text(encoding="utf-8").split("\n")
    current = None
    for index, line in enumerate(lines):
        if line.startswith("[node"):
            bone = re.match(r'\[node name="([^"]+)" type="Bone2D" parent="([^"]+)"', line)
            current = f"{bone.group(2)}/{bone.group(1)}" if bone else None
            if line.startswith('[node name="Rig" type="Skeleton2D" parent="."]'):
                current = "Rig"
            continue
        if current is None:
            continue
        x, y = rig_position if current == "Rig" else node_positions.get(current, (None, None))
        if x is None:
            continue
        if line.startswith("position = "):
            lines[index] = "position = Vector2(%s, %s)" % (format_number(x), format_number(y))
        elif line.startswith("rest = ") and current != "Rig":
            lines[index] = "rest = Transform2D(1, 0, 0, 1, %s, %s)" % (
                format_number(x), format_number(y)
            )
    path.write_text("\n".join(lines), encoding="utf-8", newline="\n")


def ref_bones_parent(reference: dict, name: str):
    for bone in reference["bones"]:
        if bone["name"] == name:
            return bone["parent"]
    return None


if __name__ == "__main__":
    sys.exit(main())
