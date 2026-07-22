"""Render the current prototype character without starting Godot.

This is a visual-iteration helper, not a second runtime renderer. Geometry,
palette and idle angles mirror character_visual.tscn,
prototype_character_rig.gd and prototype_character_renderer.gd.
"""

from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw


CANVAS_SIZE = (512, 768)
SUPERSAMPLING = 3
MODEL_SCALE = 6.4
MODEL_ORIGIN = (256.0, 680.0)

SHELL = "#e7dcc5"
SHELL_SHADOW = "#9ba8b5"
UNDERSUIT = "#202a3a"
OUTLINE = "#121823"
ACCENT = "#e36b45"
EYE = "#79d5e7"


IDLE_ANGLES = {
    "Hips/LegBackUpper": 7.0,
    "Hips/LegBackUpper/LegBackLower": -4.0,
    "Hips/LegBackUpper/LegBackLower/FootBack": -3.0,
    "Hips/LegFrontUpper": -10.0,
    "Hips/LegFrontUpper/LegFrontLower": 7.0,
    "Hips/LegFrontUpper/LegFrontLower/FootFront": 3.0,
    "Hips/Spine": -2.0,
    "Hips/Spine/Head": 2.0,
    "Hips/Spine/ArmBackUpper": -8.0,
    "Hips/Spine/ArmBackUpper/ArmBackFore": 9.0,
    "Hips/Spine/ArmBackUpper/ArmBackFore/HandBack": 0.0,
    "Hips/Spine/ArmFrontUpper": 13.0,
    "Hips/Spine/ArmFrontUpper/ArmFrontFore": -12.0,
    "Hips/Spine/ArmFrontUpper/ArmFrontFore/HandFront": 0.0,
}


class Bone:
    def __init__(self, name: str, offset: tuple[float, float], parent: "Bone | None" = None):
        self.name = name
        self.offset = offset
        self.parent = parent

    @property
    def path(self) -> str:
        if self.parent is None:
            return self.name
        return f"{self.parent.path}/{self.name}"

    def global_transform(self) -> tuple[tuple[float, float], float]:
        if self.parent is None:
            position = self.offset
            parent_rotation = 0.0
        else:
            parent_position, parent_rotation = self.parent.global_transform()
            position = add(parent_position, rotate(self.offset, parent_rotation))
        rotation = parent_rotation + IDLE_ANGLES.get(self.path, 0.0)
        return position, rotation


def build_rig() -> dict[str, Bone]:
    bones: dict[str, Bone] = {}

    def bone(name: str, offset: tuple[float, float], parent: Bone | None = None) -> Bone:
        node = Bone(name, offset, parent)
        bones[node.path] = node
        return node

    hips = bone("Hips", (0.0, -43.0))

    leg_back_upper = bone("LegBackUpper", (-4.0, 0.0), hips)
    leg_back_lower = bone("LegBackLower", (0.0, 22.0), leg_back_upper)
    foot_back = bone("FootBack", (0.0, 21.0), leg_back_lower)
    bone("End", (14.0, 1.0), foot_back)

    leg_front_upper = bone("LegFrontUpper", (4.0, 0.0), hips)
    leg_front_lower = bone("LegFrontLower", (0.0, 22.0), leg_front_upper)
    foot_front = bone("FootFront", (0.0, 21.0), leg_front_lower)
    bone("End", (15.0, 1.0), foot_front)

    spine = bone("Spine", (0.0, -22.0), hips)
    head = bone("Head", (1.0, -5.0), spine)
    bone("End", (3.0, -16.0), head)

    arm_back_upper = bone("ArmBackUpper", (-3.0, -2.0), spine)
    arm_back_fore = bone("ArmBackFore", (0.0, 19.0), arm_back_upper)
    hand_back = bone("HandBack", (0.0, 17.0), arm_back_fore)
    bone("End", (0.0, 9.0), hand_back)

    arm_front_upper = bone("ArmFrontUpper", (4.0, -2.0), spine)
    arm_front_fore = bone("ArmFrontFore", (0.0, 19.0), arm_front_upper)
    hand_front = bone("HandFront", (0.0, 17.0), arm_front_fore)
    bone("End", (0.0, 9.0), hand_front)
    return bones


def add(a: tuple[float, float], b: tuple[float, float]) -> tuple[float, float]:
    return a[0] + b[0], a[1] + b[1]


def sub(a: tuple[float, float], b: tuple[float, float]) -> tuple[float, float]:
    return a[0] - b[0], a[1] - b[1]


def mul(a: tuple[float, float], scalar: float) -> tuple[float, float]:
    return a[0] * scalar, a[1] * scalar


def rotate(point: tuple[float, float], degrees: float) -> tuple[float, float]:
    angle = math.radians(degrees)
    cosine, sine = math.cos(angle), math.sin(angle)
    return point[0] * cosine - point[1] * sine, point[0] * sine + point[1] * cosine


def normalized(vector: tuple[float, float]) -> tuple[float, float]:
    length = math.hypot(*vector)
    return (0.0, 0.0) if length == 0.0 else (vector[0] / length, vector[1] / length)


def normal(vector: tuple[float, float]) -> tuple[float, float]:
    return -vector[1], vector[0]


def mix(a: tuple[float, float], b: tuple[float, float], weight: float) -> tuple[float, float]:
    return a[0] + (b[0] - a[0]) * weight, a[1] + (b[1] - a[1]) * weight


def color(hex_color: str, alpha: int = 255) -> tuple[int, int, int, int]:
    value = hex_color.lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), alpha


def darkened(hex_color: str, amount: float) -> tuple[int, int, int, int]:
    red, green, blue, _ = color(hex_color)
    factor = 1.0 - amount
    return round(red * factor), round(green * factor), round(blue * factor), 255


def lightened(hex_color: str, amount: float) -> tuple[int, int, int, int]:
    red, green, blue, _ = color(hex_color)
    return (
        round(red + (255 - red) * amount),
        round(green + (255 - green) * amount),
        round(blue + (255 - blue) * amount),
        255,
    )


class Renderer:
    def __init__(self, image: Image.Image, bones: dict[str, Bone]):
        self.image = image
        self.draw = ImageDraw.Draw(image, "RGBA")
        self.bones = bones
        self.scale = MODEL_SCALE * SUPERSAMPLING
        self.origin = tuple(value * SUPERSAMPLING for value in MODEL_ORIGIN)

    def screen(self, point: tuple[float, float]) -> tuple[float, float]:
        return self.origin[0] + point[0] * self.scale, self.origin[1] + point[1] * self.scale

    def width(self, value: float) -> int:
        return max(1, round(value * self.scale))

    def point(self, path: str) -> tuple[float, float]:
        return self.bones[path].global_transform()[0]

    def ellipse(self, center: tuple[float, float], radius: float, fill) -> None:
        x, y = self.screen(center)
        r = radius * self.scale
        self.draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)

    def line(self, points: list[tuple[float, float]], fill, width: float) -> None:
        self.draw.line([self.screen(point) for point in points], fill=fill, width=self.width(width), joint="curve")

    def polygon(self, points: list[tuple[float, float]], fill) -> None:
        self.draw.polygon([self.screen(point) for point in points], fill=fill)

    def panel(self, points: list[tuple[float, float]], fill) -> None:
        self.polygon(points, color(OUTLINE))
        center = (
            sum(point[0] for point in points) / len(points),
            sum(point[1] for point in points) / len(points),
        )
        self.polygon([mix(center, point, 0.84) for point in points], fill)

    def capsule(self, start, end, width: float, fill, outline) -> None:
        outline_width = width + 3.5
        self.line([start, end], outline, outline_width)
        self.ellipse(start, outline_width * 0.5, outline)
        self.ellipse(end, outline_width * 0.5, outline)
        self.line([start, end], fill, width)
        self.ellipse(start, width * 0.5, fill)
        self.ellipse(end, width * 0.5, fill)
        highlight = (-1.2, -1.2)
        self.line([add(start, highlight), add(end, highlight)], lightened(fill_to_hex(fill), 0.16), max(1.2, width * 0.18))

    def joint(self, position, radius: float, fill) -> None:
        self.ellipse(position, radius + 1.8, color(OUTLINE))
        self.ellipse(position, radius, fill)

    def leg(self, side: str, armor, joint_color) -> None:
        upper = f"Hips/Leg{side}Upper"
        lower = f"{upper}/Leg{side}Lower"
        foot = f"{lower}/Foot{side}"
        hip, knee, ankle, toe = self.point(upper), self.point(lower), self.point(foot), self.point(f"{foot}/End")
        self.capsule(hip, knee, 11.0, armor, color(OUTLINE))
        self.joint(knee, 6.2, joint_color)
        self.capsule(knee, ankle, 9.0, darkened(fill_to_hex(armor), 0.06), color(OUTLINE))
        self.boot(ankle, toe, armor)

    def arm(self, side: str, armor, joint_color) -> None:
        upper = f"Hips/Spine/Arm{side}Upper"
        fore = f"{upper}/Arm{side}Fore"
        hand = f"{fore}/Hand{side}"
        shoulder, elbow, wrist, fingers = self.point(upper), self.point(fore), self.point(hand), self.point(f"{hand}/End")
        self.joint(shoulder, 6.5, joint_color)
        self.capsule(shoulder, elbow, 9.0, armor, color(OUTLINE))
        self.joint(elbow, 5.2, joint_color)
        self.capsule(elbow, wrist, 7.5, darkened(fill_to_hex(armor), 0.05), color(OUTLINE))
        self.capsule(wrist, fingers, 6.3, lightened(UNDERSUIT, 0.12), color(OUTLINE))

    def torso(self) -> None:
        hips, chest = self.point("Hips"), self.point("Hips/Spine")
        axis = normalized(sub(chest, hips))
        sideways = normal(axis)
        points = [
            add(hips, mul(sideways, 10.5)),
            add(chest, mul(sideways, 14.0)),
            sub(chest, mul(sideways, 12.0)),
            sub(hips, mul(sideways, 9.5)),
        ]
        self.panel(points, color(SHELL))
        inset = [
            add(add(hips, mul(axis, 2.0)), mul(sideways, 5.0)),
            add(sub(chest, mul(axis, 3.0)), mul(sideways, 7.0)),
            sub(sub(chest, mul(axis, 3.0)), mul(sideways, 6.0)),
            sub(add(hips, mul(axis, 2.0)), mul(sideways, 4.5)),
        ]
        self.polygon(inset, color(UNDERSUIT))
        self.capsule(add(hips, mul(sideways, 8.0)), sub(hips, mul(sideways, 8.0)), 9.0, color(SHELL_SHADOW), color(OUTLINE))

    def head(self) -> None:
        neck, head_end = self.point("Hips/Spine/Head"), self.point("Hips/Spine/Head/End")
        center = mix(neck, head_end, 0.62)
        axis = normalized(sub(head_end, neck))
        sideways = normal(axis)
        points = [
            add(add(center, mul(axis, 11.5)), mul(sideways, 7.0)),
            sub(add(center, mul(axis, 10.0)), mul(sideways, 7.5)),
            sub(sub(center, mul(axis, 8.0)), mul(sideways, 8.5)),
            add(sub(center, mul(axis, 10.0)), mul(sideways, 5.5)),
        ]
        self.panel(points, color(SHELL))
        visor_start = sub(sub(center, mul(axis, 1.0)), mul(sideways, 7.5))
        visor_end = sub(add(center, mul(axis, 4.0)), mul(sideways, 8.5))
        self.line([visor_start, visor_end], color(OUTLINE), 4.5)
        self.ellipse(visor_end, 1.8, color(EYE))

    def sash(self) -> None:
        hips, chest = self.point("Hips"), self.point("Hips/Spine")
        axis = normalized(sub(chest, hips))
        sideways = normal(axis)
        belt = mix(hips, chest, 0.18)
        self.line([add(belt, mul(sideways, 11.0)), sub(belt, mul(sideways, 10.0))], color(OUTLINE), 7.5)
        self.line([add(belt, mul(sideways, 10.0)), sub(belt, mul(sideways, 9.0))], color(ACCENT), 4.5)
        neck = self.point("Hips/Spine/Head")
        scarf = [
            add(neck, mul(sideways, 8.0)),
            sub(neck, mul(sideways, 8.0)),
            sub(sub(neck, mul(sideways, 12.0)), mul(axis, 2.0)),
            sub(add(neck, mul(sideways, 4.0)), mul(axis, 5.0)),
        ]
        self.panel(scarf, color(ACCENT))
        tail = [
            sub(add(neck, mul(sideways, 3.0)), mul(axis, 2.0)),
            add(add(neck, mul(sideways, 2.0)), mul(axis, 3.0)),
            add(sub(neck, mul(sideways, 17.0)), mul(axis, 8.0)),
            sub(sub(neck, mul(sideways, 12.0)), mul(axis, 1.0)),
        ]
        self.polygon(tail, darkened(ACCENT, 0.1))

    def boot(self, ankle, toe, fill) -> None:
        direction = normalized(sub(toe, ankle))
        sideways = normal(direction)
        points = [
            add(ankle, mul(sideways, 5.5)),
            add(toe, mul(sideways, 5.0)),
            sub(add(toe, mul(direction, 3.0)), mul(sideways, 4.0)),
            sub(ankle, mul(sideways, 5.0)),
        ]
        self.panel(points, darkened(fill_to_hex(fill), 0.08))

    def render(self) -> None:
        self.leg("Back", color(SHELL_SHADOW), darkened(UNDERSUIT, 0.18))
        self.arm("Back", color(SHELL_SHADOW), darkened(UNDERSUIT, 0.18))
        self.torso()
        self.head()
        self.sash()
        self.leg("Front", color(SHELL), color(UNDERSUIT))
        self.arm("Front", color(SHELL), color(UNDERSUIT))


def fill_to_hex(fill: tuple[int, int, int, int] | str) -> str:
    if isinstance(fill, str):
        return fill
    return "#%02x%02x%02x" % fill[:3]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("assets/concepts/prototype_character/current_character_idle.png"),
    )
    args = parser.parse_args()
    target_size = tuple(value * SUPERSAMPLING for value in CANVAS_SIZE)
    image = Image.new("RGBA", target_size, (0, 0, 0, 0))
    Renderer(image, build_rig()).render()
    image = image.resize(CANVAS_SIZE, Image.Resampling.LANCZOS)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    image.save(args.output)
    print(args.output.resolve())


if __name__ == "__main__":
    main()
