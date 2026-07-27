from __future__ import annotations

import json
import math
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import bpy
from mathutils import Vector

SVG_NS = "{http://www.w3.org/2000/svg}"
SVG_SCALE = 100.0
DEPTH = 0.18


def parse_args() -> tuple[Path, Path]:
    argv = sys.argv
    args = argv[argv.index("--") + 1:] if "--" in argv else []

    input_svg = None
    output_dir = None

    index = 0
    while index < len(args):
        arg = args[index]

        if arg == "--input-svg" and index + 1 < len(args):
            input_svg = Path(args[index + 1]).resolve()
            index += 2
        elif arg == "--output-dir" and index + 1 < len(args):
            output_dir = Path(args[index + 1]).resolve()
            index += 2
        else:
            raise ValueError(f"Argument inconnu ou incomplet : {arg}")

    if input_svg is None or output_dir is None:
        raise ValueError("Arguments requis : --input-svg et --output-dir")

    if not input_svg.is_file():
        raise FileNotFoundError(f"SVG introuvable : {input_svg}")

    output_dir.mkdir(parents=True, exist_ok=True)
    return input_svg, output_dir


def clear_scene() -> None:
    if bpy.context.mode != "OBJECT":
        bpy.ops.object.mode_set(mode="OBJECT")

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)


def hex_to_rgba(value: str) -> tuple[float, float, float, float]:
    value = value.strip().lstrip("#")

    if len(value) != 6:
        return 0.6, 0.65, 0.7, 1.0

    return (
        int(value[0:2], 16) / 255.0,
        int(value[2:4], 16) / 255.0,
        int(value[4:6], 16) / 255.0,
        1.0,
    )


def material_for(name: str, fill: str) -> bpy.types.Material:
    material = bpy.data.materials.new(f"MAT_{name}")
    color = hex_to_rgba(fill)
    material.diffuse_color = color

    # Compatible Blender 5.2. Le warning de dépréciation éventuel n'est pas bloquant.
    material.use_nodes = True

    node = material.node_tree.nodes.get("Principled BSDF")
    if node is not None:
        node.inputs["Base Color"].default_value = color
        node.inputs["Roughness"].default_value = 0.9
        node.inputs["Metallic"].default_value = 0.0

    return material


def add_rect(name, x, y, width, height, canvas_width, canvas_height, fill):
    center_x = ((x + width / 2.0) - canvas_width / 2.0) / SVG_SCALE
    center_z = (canvas_height / 2.0 - (y + height / 2.0)) / SVG_SCALE

    bpy.ops.mesh.primitive_cube_add(location=(center_x, 0.0, center_z))
    obj = bpy.context.active_object
    obj.name = name
    obj.dimensions = (width / SVG_SCALE, DEPTH, height / SVG_SCALE)

    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(material_for(name, fill))
    return obj


def add_circle(name, cx, cy, radius, canvas_width, canvas_height, fill):
    center_x = (cx - canvas_width / 2.0) / SVG_SCALE
    center_z = (canvas_height / 2.0 - cy) / SVG_SCALE

    bpy.ops.mesh.primitive_cylinder_add(
        vertices=12,
        radius=radius / SVG_SCALE,
        depth=DEPTH,
        location=(center_x, 0.0, center_z),
        rotation=(math.radians(90.0), 0.0, 0.0),
    )

    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(material_for(name, fill))
    return obj


def build_from_svg(svg_path: Path):
    root = ET.parse(svg_path).getroot()
    view_box = root.attrib.get("viewBox", "0 0 320 320").split()

    if len(view_box) != 4:
        raise ValueError("viewBox invalide")

    _, _, canvas_width_text, canvas_height_text = view_box
    canvas_width = float(canvas_width_text)
    canvas_height = float(canvas_height_text)

    objects = []

    for element in root.iter():
        tag = element.tag
        name = element.attrib.get("id", "SVG_Part")
        fill = element.attrib.get("fill", "#9aa9b8")

        if tag == f"{SVG_NS}rect":
            objects.append(
                add_rect(
                    name,
                    float(element.attrib["x"]),
                    float(element.attrib["y"]),
                    float(element.attrib["width"]),
                    float(element.attrib["height"]),
                    canvas_width,
                    canvas_height,
                    fill,
                )
            )
        elif tag == f"{SVG_NS}circle":
            objects.append(
                add_circle(
                    name,
                    float(element.attrib["cx"]),
                    float(element.attrib["cy"]),
                    float(element.attrib["r"]),
                    canvas_width,
                    canvas_height,
                    fill,
                )
            )

    if not objects:
        raise RuntimeError("Aucun objet compatible trouvé dans le SVG")

    return objects


def point_at(obj, target: Vector) -> None:
    direction = target - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def select_render_engine(scene: bpy.types.Scene) -> str:
    """
    Sélectionne automatiquement un moteur disponible.

    Blender 4.x a utilisé BLENDER_EEVEE_NEXT.
    Blender 5.2 expose de nouveau BLENDER_EEVEE.
    Le fallback Workbench permet au smoke test de rester utile si Eevee change.
    """
    candidates = (
        "BLENDER_EEVEE",
        "BLENDER_EEVEE_NEXT",
        "BLENDER_WORKBENCH",
    )

    errors = []

    for candidate in candidates:
        try:
            scene.render.engine = candidate
            print(f"BTGAME_RENDER_ENGINE={candidate}")
            return candidate
        except (TypeError, ValueError) as exc:
            errors.append(f"{candidate}: {exc}")

    details = " | ".join(errors)
    raise RuntimeError(
        "Aucun moteur de rendu compatible n'a pu être sélectionné. "
        f"Détails : {details}"
    )


def configure_scene() -> None:
    scene = bpy.context.scene
    select_render_engine(scene)

    scene.render.resolution_x = 512
    scene.render.resolution_y = 512
    scene.render.resolution_percentage = 100
    scene.world.color = (0.035, 0.045, 0.06)

    bpy.ops.object.camera_add(location=(0.0, -7.5, 0.0))
    camera = bpy.context.active_object
    camera.name = "CAM_Smoke"
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = 4.2
    point_at(camera, Vector((0.0, 0.0, 0.0)))
    scene.camera = camera

    bpy.ops.object.light_add(type="AREA", location=(-3.0, -4.0, 5.0))
    key = bpy.context.active_object
    key.name = "LGT_Key"
    key.data.energy = 900.0
    key.data.shape = "DISK"
    key.data.size = 5.0
    point_at(key, Vector((0.0, 0.0, 0.0)))

    bpy.ops.object.light_add(type="AREA", location=(3.0, -2.0, 1.0))
    fill = bpy.context.active_object
    fill.name = "LGT_Fill"
    fill.data.energy = 350.0
    fill.data.size = 4.0
    point_at(fill, Vector((0.0, 0.0, 0.0)))


def save_outputs(output_dir: Path, objects) -> None:
    blend_path = output_dir / "pipeline_smoke.blend"
    preview_path = output_dir / "pipeline_smoke_preview.png"
    glb_path = output_dir / "pipeline_smoke.glb"
    metadata_path = output_dir / "pipeline_smoke_metadata.json"

    bpy.context.scene.render.filepath = str(preview_path)

    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))
    bpy.ops.render.render(write_still=True)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        export_apply=True,
        export_cameras=False,
        export_lights=False,
    )

    metadata = {
        "status": "ok",
        "blender_version": bpy.app.version_string,
        "render_engine": bpy.context.scene.render.engine,
        "object_count": len(objects),
        "objects": sorted(obj.name for obj in objects),
    }
    metadata_path.write_text(json.dumps(metadata, indent=2), encoding="utf-8")

    for path in (blend_path, preview_path, glb_path, metadata_path):
        if not path.is_file() or path.stat().st_size == 0:
            raise RuntimeError(f"Sortie absente ou vide : {path}")

    print(f"BTGAME_BLENDER_SMOKE_OK objects={len(objects)}")


def main() -> None:
    input_svg, output_dir = parse_args()
    clear_scene()
    objects = build_from_svg(input_svg)
    configure_scene()
    save_outputs(output_dir, objects)


if __name__ == "__main__":
    main()
