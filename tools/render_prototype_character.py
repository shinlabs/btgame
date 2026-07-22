"""Render the current body-only prototype character without starting Godot."""

from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw


CANVAS_SIZE = (512, 768)
SUPERSAMPLING = 3
MODEL_SCALE = 6.4
MODEL_ORIGIN = (256.0, 680.0)

BODY = "#e8dec9"
REAR_LIMB = "#aab5bf"
OUTLINE = "#18212c"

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


def add(a, b):
    return a[0] + b[0], a[1] + b[1]


def sub(a, b):
    return a[0] - b[0], a[1] - b[1]


def mul(a, scalar):
    return a[0] * scalar, a[1] * scalar


def mix(a, b, weight):
    return a[0] + (b[0] - a[0]) * weight, a[1] + (b[1] - a[1]) * weight


def rotate(point, degrees):
    angle = math.radians(degrees)
    cosine, sine = math.cos(angle), math.sin(angle)
    return point[0] * cosine - point[1] * sine, point[0] * sine + point[1] * cosine


def normalized(vector):
    length = math.hypot(*vector)
    return (0.0, 0.0) if length == 0.0 else (vector[0] / length, vector[1] / length)


def normal(vector):
    return -vector[1], vector[0]


def rgba(hex_color):
    value = hex_color.lstrip("#")
    return int(value[0:2], 16), int(value[2:4], 16), int(value[4:6], 16), 255


class Bone:
    def __init__(self, name, offset, parent=None):
        self.name = name
        self.offset = offset
        self.parent = parent

    @property
    def path(self):
        return self.name if self.parent is None else f"{self.parent.path}/{self.name}"

    def global_transform(self):
        if self.parent is None:
            position, parent_rotation = self.offset, 0.0
        else:
            parent_position, parent_rotation = self.parent.global_transform()
            position = add(parent_position, rotate(self.offset, parent_rotation))
        return position, parent_rotation + IDLE_ANGLES.get(self.path, 0.0)


def build_rig():
    bones = {}

    def bone(name, offset, parent=None):
        node = Bone(name, offset, parent)
        bones[node.path] = node
        return node

    hips = bone("Hips", (0.0, -43.0))
    back_thigh = bone("LegBackUpper", (-4.0, 0.0), hips)
    back_shin = bone("LegBackLower", (0.0, 22.0), back_thigh)
    back_foot = bone("FootBack", (0.0, 21.0), back_shin)
    bone("End", (8.0, 1.0), back_foot)

    front_thigh = bone("LegFrontUpper", (4.0, 0.0), hips)
    front_shin = bone("LegFrontLower", (0.0, 22.0), front_thigh)
    front_foot = bone("FootFront", (0.0, 21.0), front_shin)
    bone("End", (9.0, 1.0), front_foot)

    spine = bone("Spine", (0.0, -22.0), hips)
    head = bone("Head", (1.0, -5.0), spine)
    bone("End", (3.0, -16.0), head)

    back_upper_arm = bone("ArmBackUpper", (-3.0, -2.0), spine)
    back_forearm = bone("ArmBackFore", (0.0, 14.0), back_upper_arm)
    back_hand = bone("HandBack", (0.0, 13.0), back_forearm)
    bone("End", (0.0, 7.0), back_hand)

    front_upper_arm = bone("ArmFrontUpper", (4.0, -2.0), spine)
    front_forearm = bone("ArmFrontFore", (0.0, 14.0), front_upper_arm)
    front_hand = bone("HandFront", (0.0, 13.0), front_forearm)
    bone("End", (0.0, 7.0), front_hand)
    return bones


class Renderer:
    def __init__(self, image, bones):
        self.image = image
        self.draw = ImageDraw.Draw(image, "RGBA")
        self.bones = bones
        self.scale = MODEL_SCALE * SUPERSAMPLING
        self.origin = tuple(value * SUPERSAMPLING for value in MODEL_ORIGIN)

    def screen(self, point):
        return self.origin[0] + point[0] * self.scale, self.origin[1] + point[1] * self.scale

    def width(self, value):
        return max(1, round(value * self.scale))

    def point(self, path):
        return self.bones[path].global_transform()[0]

    def circle(self, center, radius, fill):
        x, y = self.screen(center)
        r = radius * self.scale
        self.draw.ellipse((x - r, y - r, x + r, y + r), fill=fill)

    def line(self, start, end, fill, width):
        self.draw.line([self.screen(start), self.screen(end)], fill=fill, width=self.width(width))

    def polygon(self, points, fill):
        self.draw.polygon([self.screen(point) for point in points], fill=fill)

    def capsule(self, start, end, width, fill):
        outline_width = width + 1.8
        self.line(start, end, rgba(OUTLINE), outline_width)
        self.circle(start, outline_width * 0.5, rgba(OUTLINE))
        self.circle(end, outline_width * 0.5, rgba(OUTLINE))
        self.line(start, end, fill, width)
        self.circle(start, width * 0.5, fill)
        self.circle(end, width * 0.5, fill)

    def filled_outline(self, points, fill):
        self.polygon(points, rgba(OUTLINE))
        center = (
            sum(point[0] for point in points) / len(points),
            sum(point[1] for point in points) / len(points),
        )
        self.polygon([mix(center, point, 0.88) for point in points], fill)

    def leg(self, side, fill):
        upper = f"Hips/Leg{side}Upper"
        lower = f"{upper}/Leg{side}Lower"
        foot = f"{lower}/Foot{side}"
        hip, knee = self.point(upper), self.point(lower)
        ankle, toe = self.point(foot), self.point(f"{foot}/End")
        self.capsule(hip, knee, 6.7, fill)
        self.capsule(knee, ankle, 5.8, fill)
        self.foot(ankle, toe, fill)

    def arm(self, side, fill):
        upper = f"Hips/Spine/Arm{side}Upper"
        fore = f"{upper}/Arm{side}Fore"
        hand = f"{fore}/Hand{side}"
        shoulder, elbow = self.point(upper), self.point(fore)
        wrist, fingers = self.point(hand), self.point(f"{hand}/End")
        self.capsule(shoulder, elbow, 5.8, fill)
        self.capsule(elbow, wrist, 5.0, fill)
        self.capsule(wrist, fingers, 5.4, fill)

    def body(self):
        hips, chest = self.point("Hips"), self.point("Hips/Spine")
        axis = normalized(sub(chest, hips))
        sideways = normal(axis)
        waist = add(hips, mul(axis, 1.0))
        shoulders = sub(chest, mul(axis, 1.0))
        torso = [
            sub(waist, mul(sideways, 5.2)),
            sub(shoulders, mul(sideways, 6.8)),
            add(shoulders, mul(sideways, 6.8)),
            add(waist, mul(sideways, 5.8)),
        ]
        self.filled_outline(torso, rgba(BODY))
        self.capsule(sub(hips, mul(axis, 2.0)), add(hips, mul(axis, 3.5)), 11.5, rgba(BODY))

        neck = self.point("Hips/Spine/Head")
        self.capsule(add(chest, mul(axis, 0.5)), sub(neck, mul(axis, 0.5)), 5.8, rgba(BODY))

    def head(self):
        neck = self.point("Hips/Spine/Head")
        head_end = self.point("Hips/Spine/Head/End")
        axis = normalized(sub(head_end, neck))
        center = mix(neck, head_end, 0.62)
        self.capsule(sub(center, mul(axis, 2.7)), add(center, mul(axis, 2.7)), 12.8, rgba(BODY))

    def foot(self, ankle, toe, fill):
        direction = normalized(sub(toe, ankle))
        down = normal(direction)
        heel = add(sub(ankle, mul(direction, 0.8)), mul(down, 0.7))
        tip = add(add(toe, mul(direction, 1.2)), mul(down, 0.7))
        self.capsule(heel, tip, 5.4, fill)

    def render(self):
        self.leg("Back", rgba(REAR_LIMB))
        self.arm("Back", rgba(REAR_LIMB))
        self.body()
        self.head()
        self.leg("Front", rgba(BODY))
        self.arm("Front", rgba(BODY))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--output",
        type=Path,
        default=Path("assets/concepts/prototype_character/current_character_idle.png"),
    )
    args = parser.parse_args()
    high_resolution = tuple(value * SUPERSAMPLING for value in CANVAS_SIZE)
    image = Image.new("RGBA", high_resolution, (0, 0, 0, 0))
    Renderer(image, build_rig()).render()
    image = image.resize(CANVAS_SIZE, Image.Resampling.LANCZOS)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    image.save(args.output)
    print(args.output.resolve())


if __name__ == "__main__":
    main()
