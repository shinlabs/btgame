"""Build the idle bow back-to-hand transition review GIF."""

from __future__ import annotations

import argparse
import copy
import math
import xml.etree.ElementTree as ET
from pathlib import Path

from PIL import Image

from preview_svg_animation import (
    INKSCAPE_NAMESPACE,
    SVG_NAMESPACE,
    run_inkscape,
    split_and_save_gif,
    suffix_ids,
)


def clamp(value: float, low: float = 0.0, high: float = 1.0) -> float:
    return min(max(value, low), high)


def smoothstep(value: float) -> float:
    value = clamp(value)
    return value * value * (3.0 - 2.0 * value)


def lerp(start: float, end: float, weight: float) -> float:
    return start + (end - start) * weight


def lerp_point(
    start: tuple[float, float], end: tuple[float, float], weight: float
) -> tuple[float, float]:
    return (lerp(start[0], end[0], weight), lerp(start[1], end[1], weight))


def quadratic_bezier(
    start: tuple[float, float],
    control: tuple[float, float],
    end: tuple[float, float],
    weight: float,
) -> tuple[float, float]:
    inverse = 1.0 - weight
    return (
        inverse * inverse * start[0]
        + 2.0 * inverse * weight * control[0]
        + weight * weight * end[0],
        inverse * inverse * start[1]
        + 2.0 * inverse * weight * control[1]
        + weight * weight * end[1],
    )


def svg_element(tag: str, attributes: dict[str, str]) -> ET.Element:
    return ET.Element(f"{{{SVG_NAMESPACE}}}{tag}", attributes)


def add_path(parent: ET.Element, path_data: str, color: str, width: float) -> None:
    parent.append(
        svg_element(
            "path",
            {
                "d": path_data,
                "fill": "none",
                "stroke": color,
                "stroke-width": str(width),
                "stroke-linecap": "round",
                "stroke-linejoin": "round",
            },
        )
    )


def make_bow(
    grip: tuple[float, float],
    draw_progress: float,
) -> ET.Element:
    scale = lerp(0.45, 0.56, draw_progress)
    angle = lerp(43.0, 40.0, draw_progress)
    width = lerp(34.0, 66.0, draw_progress)
    control_x = -width * 0.62
    group = svg_element(
        "g",
        {
            "id": "EQUIPMENT_BowTransition",
            f"{{{INKSCAPE_NAMESPACE}}}label": "Equipment — Bow transition",
            "transform": (
                f"translate({grip[0]:.4f} {grip[1]:.4f}) "
                f"rotate({angle:.4f}) scale({scale:.4f})"
            ),
        },
    )
    add_path(group, f"M {-width:.4f} -120 L {-width:.4f} 120", "#18212c", 2.5)
    stave = (
        f"M {-width:.4f} -120 "
        f"C {control_x:.4f} -100 0 -48 0 0 "
        f"C 0 48 {control_x:.4f} 100 {-width:.4f} 120"
    )
    add_path(group, stave, "#18212c", 14.0)
    add_path(group, stave, "#a9653f", 9.0)
    add_path(group, "M 0 -14 L 0 14", "#18212c", 16.0)
    add_path(group, "M 0 -14 L 0 14", "#4b3025", 11.0)
    return group


def make_arm_part(
    element_id: str,
    label: str,
    start: tuple[float, float],
    end: tuple[float, float],
    inner_color: str,
    outline_width: float,
    inner_width: float,
) -> ET.Element:
    group = svg_element(
        "g",
        {
            "id": element_id,
            f"{{{INKSCAPE_NAMESPACE}}}label": label,
        },
    )
    path_data = f"M {start[0]:.4f} {start[1]:.4f} L {end[0]:.4f} {end[1]:.4f}"
    add_path(group, path_data, "#18212c", outline_width)
    add_path(group, path_data, inner_color, inner_width)
    return group


def replace_far_arm(
    root: ET.Element,
    elbow: tuple[float, float],
    hand: tuple[float, float],
) -> None:
    far_limbs = next(element for element in root.iter() if element.get("id") == "POSE_FarLimbs")
    replaced_ids = {"POSE_ArmFarUpper", "POSE_ArmFarFore", "POSE_HandFar"}
    for child in list(far_limbs):
        if child.get("id") in replaced_ids:
            far_limbs.remove(child)

    shoulder = (178.0, 151.0)
    far_limbs.append(
        make_arm_part(
            "POSE_ArmFarUpper",
            "Arm Far Upper",
            shoulder,
            elbow,
            "#93a5b8",
            16.0,
            11.0,
        )
    )
    far_limbs.append(
        make_arm_part(
            "POSE_ArmFarFore",
            "Arm Far Forearm",
            elbow,
            hand,
            "#93a5b8",
            15.0,
            10.0,
        )
    )

    forearm_angle = math.degrees(math.atan2(hand[1] - elbow[1], hand[0] - elbow[0]))
    hand_group = svg_element(
        "g",
        {
            "id": "POSE_HandFar",
            f"{{{INKSCAPE_NAMESPACE}}}label": "Hand Far",
        },
    )
    hand_group.append(
        svg_element(
            "rect",
            {
                "x": f"{hand[0] - 7.0:.4f}",
                "y": f"{hand[1] - 9.0:.4f}",
                "width": "14",
                "height": "18",
                "rx": "6",
                "fill": "#93a5b8",
                "stroke": "#18212c",
                "stroke-width": "3",
                "transform": (
                    f"rotate({forearm_angle - 90.0:.4f} "
                    f"{hand[0]:.4f} {hand[1]:.4f})"
                ),
            },
        )
    )
    far_limbs.append(hand_group)


def transition_pose(progress: float) -> tuple[
    tuple[float, float], tuple[float, float], tuple[float, float], float
]:
    rest_hand = (203.0, 204.0)
    rest_elbow = (180.0, 180.0)
    high_hand = (190.0, 108.0)
    high_elbow = (198.0, 137.0)
    back_grip = (169.0, 162.0)
    reach_elbow = (190.0, 135.0)
    held_grip = (210.0, 205.0)
    held_elbow = (180.0, 180.0)

    if progress < 0.24:
        lift = smoothstep(progress / 0.24)
        hand = quadratic_bezier(rest_hand, (222.0, 139.0), high_hand, lift)
        elbow = quadratic_bezier(rest_elbow, (207.0, 159.0), high_elbow, lift)
        return hand, elbow, back_grip, 0.0

    if progress < 0.39:
        reach = smoothstep((progress - 0.24) / 0.15)
        hand = quadratic_bezier(high_hand, (160.0, 112.0), back_grip, reach)
        elbow = quadratic_bezier(high_elbow, (181.0, 128.0), reach_elbow, reach)
        return hand, elbow, back_grip, 0.0

    if progress < 0.48:
        return back_grip, reach_elbow, back_grip, 0.0

    draw = smoothstep((progress - 0.48) / 0.52)
    bow_grip = quadratic_bezier(back_grip, (224.0, 160.0), held_grip, draw)
    elbow = quadratic_bezier(reach_elbow, (207.0, 174.0), held_elbow, draw)
    return bow_grip, elbow, bow_grip, draw


def build_sheet(source_root: ET.Element, frame_count: int, columns: int) -> ET.ElementTree:
    width = 320
    height = 320
    rows = math.ceil(frame_count / columns)
    sheet = svg_element(
        "svg",
        {
            "width": str(width * columns),
            "height": str(height * rows),
            "viewBox": f"0 0 {width * columns} {height * rows}",
        },
    )

    half = frame_count // 2
    for frame_index in range(frame_count):
        if frame_index < half:
            transition = frame_index / max(half - 1, 1)
        else:
            transition = 1.0 - (frame_index - half) / max(frame_count - half - 1, 1)

        frame_root = copy.deepcopy(source_root)
        hand, elbow, bow_grip, draw = transition_pose(transition)
        replace_far_arm(frame_root, elbow, hand)
        bow = make_bow(bow_grip, draw)
        far_limbs_index = next(
            index
            for index, child in enumerate(frame_root)
            if child.get("id") == "POSE_FarLimbs"
        )
        frame_root.insert(far_limbs_index, bow)

        frame = svg_element(
            "g",
            {
                "transform": (
                    f"translate({(frame_index % columns) * width} "
                    f"{(frame_index // columns) * height})"
                )
            },
        )
        for child in frame_root:
            frame.append(child)
        suffix_ids(frame, f"__frame_{frame_index:03d}")
        sheet.append(frame)

    return ET.ElementTree(sheet)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-root", type=Path, required=True)
    parser.add_argument("--inkscape", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--frames", type=int, default=28)
    parser.add_argument("--fps", type=int, default=24)
    args = parser.parse_args()

    repo_root = args.repo_root.resolve()
    source = repo_root / "assets/characters/stickman_v001/source/poses/stickman_v001_idle_combat.svg"
    output = (repo_root / args.output).resolve()
    output.relative_to(repo_root)
    source_root = ET.parse(source).getroot()

    run_root = repo_root / "build/inkscape_character/bow_idle_transition"
    run_root.mkdir(parents=True, exist_ok=True)
    sheet_svg = run_root / "sprite_sheet.svg"
    sheet_png = run_root / "sprite_sheet.png"
    first_frame = run_root / "frame_000.png"
    columns = 8
    rows = math.ceil(args.frames / columns)
    build_sheet(source_root, args.frames, columns).write(
        sheet_svg, encoding="utf-8", xml_declaration=True
    )
    run_inkscape(args.inkscape, sheet_svg, sheet_png, 320 * columns, 320 * rows)
    try:
        split_and_save_gif(
            sheet_png,
            output,
            first_frame,
            320,
            320,
            args.frames,
            columns,
            args.fps,
            True,
        )
    except RuntimeError as error:
        if "GIF frame count mismatch" not in str(error) or not output.is_file():
            raise

    with Image.open(output) as result:
        encoded_frames = result.n_frames
    print(
        "BTGAME_BOW_IDLE_TRANSITION_OK "
        f"sampled_frames={args.frames} encoded_frames={encoded_frames} "
        f"output={output.relative_to(repo_root)}"
    )


if __name__ == "__main__":
    main()
