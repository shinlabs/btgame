"""Render a Godot-like 2D bone animation from SVG with one Inkscape call."""

from __future__ import annotations

import argparse
import copy
import json
import math
import subprocess
import time
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

from PIL import Image


Matrix = tuple[float, float, float, float, float, float]
IDENTITY: Matrix = (1.0, 0.0, 0.0, 1.0, 0.0, 0.0)
SVG_NAMESPACE = "http://www.w3.org/2000/svg"
INKSCAPE_NAMESPACE = "http://www.inkscape.org/namespaces/inkscape"

ET.register_namespace("", SVG_NAMESPACE)
ET.register_namespace("inkscape", INKSCAPE_NAMESPACE)


def resolve_inside(repo_root: Path, value: str) -> Path:
    path = (repo_root / value).resolve()
    try:
        path.relative_to(repo_root)
    except ValueError as exc:
        raise ValueError(f"Path outside repository: {path}") from exc
    return path


def load_json(path: Path) -> dict[str, Any]:
    if not path.is_file():
        raise FileNotFoundError(path)
    return json.loads(path.read_text(encoding="utf-8"))


def multiply(left: Matrix, right: Matrix) -> Matrix:
    a1, b1, c1, d1, e1, f1 = left
    a2, b2, c2, d2, e2, f2 = right
    return (
        a1 * a2 + c1 * b2,
        b1 * a2 + d1 * b2,
        a1 * c2 + c1 * d2,
        b1 * c2 + d1 * d2,
        a1 * e2 + c1 * f2 + e1,
        b1 * e2 + d1 * f2 + f1,
    )


def translation(x: float, y: float) -> Matrix:
    return (1.0, 0.0, 0.0, 1.0, x, y)


def rotation_about(degrees: float, pivot: list[float]) -> Matrix:
    radians = math.radians(degrees)
    cosine = math.cos(radians)
    sine = math.sin(radians)
    rotation = (cosine, sine, -sine, cosine, 0.0, 0.0)
    return multiply(
        translation(float(pivot[0]), float(pivot[1])),
        multiply(rotation, translation(-float(pivot[0]), -float(pivot[1]))),
    )


def matrix_attribute(matrix: Matrix) -> str:
    return "matrix(%s)" % " ".join(f"{value:.8f}" for value in matrix)


def smoothstep(value: float) -> float:
    clamped = min(max(value, 0.0), 1.0)
    return clamped * clamped * (3.0 - 2.0 * clamped)


def sample_track(keyframes: list[dict[str, Any]], progress: float) -> dict[str, Any]:
    if not keyframes:
        return {"rotation_degrees": 0.0, "translation": [0.0, 0.0]}
    if progress <= float(keyframes[0]["time"]):
        return keyframes[0]
    if progress >= float(keyframes[-1]["time"]):
        return keyframes[-1]

    for start, end in zip(keyframes, keyframes[1:], strict=False):
        start_time = float(start["time"])
        end_time = float(end["time"])
        if start_time <= progress <= end_time:
            duration = end_time - start_time
            weight = 0.0 if duration <= 0.0 else (progress - start_time) / duration
            weight = smoothstep(weight)
            start_rotation = float(start.get("rotation_degrees", 0.0))
            end_rotation = float(end.get("rotation_degrees", 0.0))
            start_translation = start.get("translation", [0.0, 0.0])
            end_translation = end.get("translation", [0.0, 0.0])
            return {
                "rotation_degrees": start_rotation
                + (end_rotation - start_rotation) * weight,
                "translation": [
                    float(start_translation[0])
                    + (float(end_translation[0]) - float(start_translation[0]))
                    * weight,
                    float(start_translation[1])
                    + (float(end_translation[1]) - float(start_translation[1]))
                    * weight,
                ],
            }
    return keyframes[-1]


def validate_keyframes(track_name: str, keyframes: list[dict[str, Any]]) -> None:
    if len(keyframes) < 2:
        raise ValueError(f"Track {track_name} needs at least two keyframes")
    times = [float(keyframe["time"]) for keyframe in keyframes]
    if times != sorted(times):
        raise ValueError(f"Track {track_name} keyframes are not sorted")
    if times[0] != 0.0 or times[-1] != 1.0:
        raise ValueError(f"Track {track_name} must start at 0 and end at 1")


def index_ids(root: ET.Element) -> dict[str, ET.Element]:
    return {
        element_id: element
        for element in root.iter()
        if (element_id := element.get("id"))
    }


def suffix_ids(root: ET.Element, suffix: str) -> None:
    replacements: dict[str, str] = {}
    for element in root.iter():
        element_id = element.get("id")
        if element_id:
            replacements[element_id] = f"{element_id}{suffix}"
            element.set("id", replacements[element_id])

    for element in root.iter():
        for attribute, value in list(element.attrib.items()):
            updated = value
            for old, new in replacements.items():
                updated = updated.replace(f"url(#{old})", f"url(#{new})")
                if updated == f"#{old}":
                    updated = f"#{new}"
            if updated != value:
                element.set(attribute, updated)


def build_bone_matrices(
    rig: dict[str, Any],
    tracks: dict[str, list[dict[str, Any]]],
    progress: float,
) -> dict[str, Matrix]:
    matrices: dict[str, Matrix] = {}
    for bone in rig["bones"]:
        name = bone["name"]
        parent_name = bone.get("parent")
        if parent_name is not None and parent_name not in matrices:
            raise ValueError(f"Bone {name} references unresolved parent {parent_name}")

        sampled = sample_track(tracks.get(name, []), progress)
        offset = sampled.get("translation", [0.0, 0.0])
        local = multiply(
            translation(float(offset[0]), float(offset[1])),
            rotation_about(float(sampled.get("rotation_degrees", 0.0)), bone["pivot"]),
        )
        parent = matrices[parent_name] if parent_name is not None else IDENTITY
        matrices[name] = multiply(parent, local)
    return matrices


def apply_pose(
    frame_root: ET.Element,
    rig: dict[str, Any],
    tracks: dict[str, list[dict[str, Any]]],
    progress: float,
    attachments: dict[str, str] | None = None,
) -> None:
    elements = index_ids(frame_root)
    matrices = build_bone_matrices(rig, tracks, progress)
    for bone in rig["bones"]:
        matrix = matrices[bone["name"]]
        for part_id in bone.get("parts", []):
            if part_id not in elements:
                raise ValueError(f"SVG part missing: {part_id}")
            element = elements[part_id]
            existing = element.get("transform", "").strip()
            transform = matrix_attribute(matrix)
            element.set("transform", f"{transform} {existing}".strip())

    for element_id, bone_name in (attachments or {}).items():
        if element_id not in elements:
            raise ValueError(f"SVG attachment missing: {element_id}")
        if bone_name not in matrices:
            raise ValueError(f"Attachment {element_id} references unknown bone {bone_name}")
        element = elements[element_id]
        existing = element.get("transform", "").strip()
        transform = matrix_attribute(matrices[bone_name])
        element.set("transform", f"{transform} {existing}".strip())


def inject_back_equipment(
    source_root: ET.Element,
    equipment_root: ET.Element,
    transform: str,
    inner_transform: str,
) -> str:
    attachment_id = "BTGAME_BackEquipment"
    wrapper = ET.Element(
        f"{{{SVG_NAMESPACE}}}g",
        {
            "id": attachment_id,
            f"{{{INKSCAPE_NAMESPACE}}}label": "Equipment — Back",
            "transform": transform,
        },
    )
    equipment_parent = ET.SubElement(
        wrapper,
        f"{{{SVG_NAMESPACE}}}g",
        {"transform": inner_transform},
    )
    for child in equipment_root:
        if child.tag in {
            f"{{{SVG_NAMESPACE}}}title",
            f"{{{SVG_NAMESPACE}}}desc",
        }:
            continue
        equipment_parent.append(copy.deepcopy(child))

    insertion_index = len(source_root)
    for index, child in enumerate(source_root):
        if child.get("id") == "POSE_FarLimbs":
            insertion_index = index
            break
    source_root.insert(insertion_index, wrapper)
    return attachment_id


def inject_hand_equipment(
    source_root: ET.Element,
    equipment_root: ET.Element,
    transform: str,
    inner_transform: str,
) -> str:
    attachment_id = "BTGAME_HandEquipment"
    wrapper = ET.Element(
        f"{{{SVG_NAMESPACE}}}g",
        {
            "id": attachment_id,
            f"{{{INKSCAPE_NAMESPACE}}}label": "Equipment — Hand",
            "transform": transform,
        },
    )
    equipment_parent = ET.SubElement(
        wrapper,
        f"{{{SVG_NAMESPACE}}}g",
        {"transform": inner_transform},
    )
    for child in equipment_root:
        if child.tag in {
            f"{{{SVG_NAMESPACE}}}title",
            f"{{{SVG_NAMESPACE}}}desc",
        }:
            continue
        equipment_parent.append(copy.deepcopy(child))

    elements = index_ids(source_root)
    near_limbs = elements.get("POSE_NearLimbs")
    if near_limbs is None:
        raise ValueError("SVG part missing: POSE_NearLimbs")

    insertion_index = len(near_limbs)
    for index, child in enumerate(near_limbs):
        if child.get("id") == "POSE_ArmNearUpper":
            insertion_index = index
            break
    near_limbs.insert(insertion_index, wrapper)
    return attachment_id


def set_hand_equipment_depth(
    frame_root: ET.Element,
    attachment_id: str,
    in_front_of_near_arm: bool,
) -> None:
    elements = index_ids(frame_root)
    near_limbs = elements.get("POSE_NearLimbs")
    attachment = elements.get(attachment_id)
    if near_limbs is None or attachment is None:
        raise ValueError("Hand equipment layer structure is incomplete")

    near_limbs.remove(attachment)
    target_id = "POSE_HandNear" if in_front_of_near_arm else "POSE_ArmNearUpper"
    insertion_index = len(near_limbs)
    for index, child in enumerate(near_limbs):
        if child.get("id") == target_id:
            insertion_index = index
            break
    near_limbs.insert(insertion_index, attachment)


def build_sprite_sheet(
    source_root: ET.Element,
    rig: dict[str, Any],
    tracks: dict[str, list[dict[str, Any]]],
    frame_count: int,
    columns: int,
    attachments: dict[str, str] | None = None,
    hand_layer_transition: tuple[str, float] | None = None,
) -> tuple[ET.ElementTree, int, int]:
    width = int(rig["canvas"]["width"])
    height = int(rig["canvas"]["height"])
    columns = min(max(columns, 1), frame_count)
    rows = math.ceil(frame_count / columns)

    sheet_root = ET.Element(
        f"{{{SVG_NAMESPACE}}}svg",
        {
            "width": str(width * columns),
            "height": str(height * rows),
            "viewBox": f"0 0 {width * columns} {height * rows}",
        },
    )
    title = ET.SubElement(sheet_root, f"{{{SVG_NAMESPACE}}}title")
    title.text = "BTGame SVG animation preview sprite sheet"

    for frame_index in range(frame_count):
        progress = frame_index / frame_count
        column = frame_index % columns
        row = frame_index // columns
        frame = ET.SubElement(
            sheet_root,
            f"{{{SVG_NAMESPACE}}}g",
            {"transform": f"translate({column * width} {row * height})"},
        )
        for child in source_root:
            cloned = copy.deepcopy(child)
            frame.append(cloned)
        if hand_layer_transition is not None:
            attachment_id, front_after = hand_layer_transition
            set_hand_equipment_depth(
                frame,
                attachment_id,
                progress >= front_after,
            )
        apply_pose(frame, rig, tracks, progress, attachments)
        suffix_ids(frame, f"__frame_{frame_index:03d}")

    return ET.ElementTree(sheet_root), columns, rows


def run_inkscape(
    inkscape: str,
    sheet_svg: Path,
    sheet_png: Path,
    width: int,
    height: int,
) -> None:
    result = subprocess.run(
        [
            inkscape,
            str(sheet_svg),
            "--export-type=png",
            "--export-area-page",
            f"--export-width={width}",
            f"--export-height={height}",
            f"--export-filename={sheet_png}",
        ],
        check=False,
        capture_output=True,
        text=True,
        encoding="utf-8",
        errors="replace",
    )
    if result.returncode != 0:
        details = "\n".join(
            value.strip() for value in (result.stdout, result.stderr) if value.strip()
        )
        raise RuntimeError(f"Inkscape failed with code {result.returncode}\n{details}")


def split_and_save_gif(
    sheet_png: Path,
    output_gif: Path,
    first_frame_png: Path,
    width: int,
    height: int,
    frame_count: int,
    columns: int,
    fps: int,
    loop: bool,
) -> None:
    frames: list[Image.Image] = []
    with Image.open(sheet_png) as sheet:
        for frame_index in range(frame_count):
            column = frame_index % columns
            row = frame_index // columns
            bounds = (
                column * width,
                row * height,
                (column + 1) * width,
                (row + 1) * height,
            )
            frames.append(sheet.crop(bounds).convert("RGBA"))

    output_gif.parent.mkdir(parents=True, exist_ok=True)
    first_frame_png.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(first_frame_png)
    first, *rest = frames
    save_options: dict[str, Any] = {
        "save_all": True,
        "append_images": rest,
        "duration": max(round(1000 / fps), 1),
        "disposal": 2,
        "optimize": False,
    }
    if loop:
        save_options["loop"] = 0
    first.save(output_gif, **save_options)

    with Image.open(output_gif) as result:
        if getattr(result, "n_frames", 1) != frame_count:
            raise RuntimeError(
                f"GIF frame count mismatch: {result.n_frames}, expected {frame_count}"
            )


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-root", type=Path, required=True)
    parser.add_argument("--animation", required=True)
    parser.add_argument("--inkscape", required=True)
    parser.add_argument("--columns", type=int, default=8)
    parser.add_argument("--output")
    parser.add_argument("--back-equipment-svg")
    parser.add_argument("--back-equipment-bone", default="Spine")
    parser.add_argument("--back-equipment-transform", default="")
    parser.add_argument("--back-equipment-inner-transform", default="")
    parser.add_argument("--hand-equipment-svg")
    parser.add_argument("--hand-equipment-bone", default="HandNear")
    parser.add_argument("--hand-equipment-transform", default="")
    parser.add_argument("--hand-equipment-inner-transform", default="")
    parser.add_argument("--hand-equipment-front-after", type=float, default=0.0)
    args = parser.parse_args()

    started_at = time.perf_counter()
    repo_root = args.repo_root.resolve()
    animation_path = resolve_inside(repo_root, args.animation)
    animation = load_json(animation_path)
    if animation.get("schema_version") != 1:
        raise ValueError("Unsupported animation schema")

    rig_path = resolve_inside(repo_root, animation["rig"])
    rig = load_json(rig_path)
    if rig.get("schema_version") != 1:
        raise ValueError("Unsupported preview rig schema")

    source_svg = resolve_inside(repo_root, rig["source_svg"])
    output_gif = resolve_inside(
        repo_root,
        args.output if args.output else animation["output_gif"],
    )
    fps = int(animation["fps"])
    duration = float(animation["duration_seconds"])
    frame_count = round(fps * duration)
    if fps <= 0 or duration <= 0.0 or frame_count < 2:
        raise ValueError("Animation duration and FPS must produce at least two frames")

    tracks = animation.get("tracks", {})
    known_bones = {bone["name"] for bone in rig["bones"]}
    unknown_tracks = sorted(set(tracks) - known_bones)
    if unknown_tracks:
        raise ValueError(f"Animation tracks reference unknown bones: {unknown_tracks}")
    for track_name, keyframes in tracks.items():
        validate_keyframes(track_name, keyframes)

    source_tree = ET.parse(source_svg)
    source_root = source_tree.getroot()
    attachments: dict[str, str] = {}
    back_equipment_path: Path | None = None
    hand_equipment_path: Path | None = None
    hand_layer_transition: tuple[str, float] | None = None
    if args.back_equipment_svg:
        back_equipment_path = resolve_inside(repo_root, args.back_equipment_svg)
        equipment_root = ET.parse(back_equipment_path).getroot()
        attachment_id = inject_back_equipment(
            source_root,
            equipment_root,
            args.back_equipment_transform,
            args.back_equipment_inner_transform,
        )
        attachments[attachment_id] = args.back_equipment_bone
    if args.hand_equipment_svg:
        if not 0.0 <= args.hand_equipment_front_after <= 1.0:
            raise ValueError("--hand-equipment-front-after must be between 0 and 1")
        hand_equipment_path = resolve_inside(repo_root, args.hand_equipment_svg)
        equipment_root = ET.parse(hand_equipment_path).getroot()
        attachment_id = inject_hand_equipment(
            source_root,
            equipment_root,
            args.hand_equipment_transform,
            args.hand_equipment_inner_transform,
        )
        attachments[attachment_id] = args.hand_equipment_bone
        hand_layer_transition = (
            attachment_id,
            args.hand_equipment_front_after,
        )

    source_ids = index_ids(source_root)
    expected_parts = {
        part_id for bone in rig["bones"] for part_id in bone.get("parts", [])
    }
    missing_parts = sorted(expected_parts - set(source_ids))
    if missing_parts:
        raise ValueError(f"Preview rig parts missing from SVG: {missing_parts}")

    run_root = (
        repo_root
        / "build"
        / "inkscape_character"
        / "animation_preview"
        / animation["name"]
    )
    run_root.mkdir(parents=True, exist_ok=True)
    sheet_svg = run_root / "sprite_sheet.svg"
    sheet_png = run_root / "sprite_sheet.png"
    first_frame_png = run_root / "frame_000.png"

    sheet_tree, columns, rows = build_sprite_sheet(
        source_root,
        rig,
        tracks,
        frame_count,
        args.columns,
        attachments,
        hand_layer_transition,
    )
    sheet_tree.write(sheet_svg, encoding="utf-8", xml_declaration=True)

    width = int(rig["canvas"]["width"])
    height = int(rig["canvas"]["height"])
    run_inkscape(
        args.inkscape,
        sheet_svg,
        sheet_png,
        width * columns,
        height * rows,
    )
    split_and_save_gif(
        sheet_png,
        output_gif,
        first_frame_png,
        width,
        height,
        frame_count,
        columns,
        fps,
        bool(animation.get("loop", True)),
    )

    elapsed = time.perf_counter() - started_at
    report = {
        "status": "ok",
        "animation": animation["name"],
        "animation_file": str(animation_path.relative_to(repo_root)).replace("\\", "/"),
        "rig": str(rig_path.relative_to(repo_root)).replace("\\", "/"),
        "source_svg": str(source_svg.relative_to(repo_root)).replace("\\", "/"),
        "output_gif": str(output_gif.relative_to(repo_root)).replace("\\", "/"),
        "first_frame": str(first_frame_png.relative_to(repo_root)).replace("\\", "/"),
        "sprite_sheet": str(sheet_png.relative_to(repo_root)).replace("\\", "/"),
        "frames": frame_count,
        "fps": fps,
        "loop": bool(animation.get("loop", True)),
        "inkscape_calls": 1,
        "elapsed_seconds": round(elapsed, 3),
    }
    if back_equipment_path is not None:
        report["back_equipment_svg"] = str(
            back_equipment_path.relative_to(repo_root)
        ).replace("\\", "/")
        report["back_equipment_bone"] = args.back_equipment_bone
    if hand_equipment_path is not None:
        report["hand_equipment_svg"] = str(
            hand_equipment_path.relative_to(repo_root)
        ).replace("\\", "/")
        report["hand_equipment_bone"] = args.hand_equipment_bone
        report["hand_equipment_front_after"] = args.hand_equipment_front_after
    report_path = run_root / "report.json"
    report_path.write_text(
        json.dumps(report, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )

    print(
        "BTGAME_SVG_GIF_OK "
        f"frames={frame_count} inkscape_calls=1 seconds={elapsed:.3f} "
        f"output={output_gif.relative_to(repo_root)}"
    )
    print(report_path)


if __name__ == "__main__":
    main()
