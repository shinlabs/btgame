"""Create an Inkscape-only key-pose draft from the approved idle source."""

from __future__ import annotations

import argparse
import re
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path


SVG_NAMESPACE = "http://www.w3.org/2000/svg"
INKSCAPE_NAMESPACE = "http://www.inkscape.org/namespaces/inkscape"
DEFAULT_SOURCE = (
    "assets/characters/stickman_v001/source/poses/"
    "stickman_v001_idle_combat.svg"
)

ET.register_namespace("", SVG_NAMESPACE)
ET.register_namespace("inkscape", INKSCAPE_NAMESPACE)


def resolve_inside(repo_root: Path, value: str) -> Path:
    path = (repo_root / value).resolve()
    try:
        path.relative_to(repo_root)
    except ValueError as exc:
        raise ValueError(f"Path outside repository: {path}") from exc
    return path


def validate_name(value: str) -> str:
    if not re.fullmatch(r"[a-z][a-z0-9_]*", value):
        raise ValueError(
            "Animation name must use lowercase letters, digits and underscores"
        )
    return value


def run_inkscape(inkscape: str, source: Path, output: Path) -> None:
    output.parent.mkdir(parents=True, exist_ok=True)
    result = subprocess.run(
        [
            inkscape,
            str(source),
            "--export-type=png",
            "--export-area-page",
            "--export-width=640",
            f"--export-filename={output}",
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


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-root", type=Path, required=True)
    parser.add_argument("--name", required=True)
    parser.add_argument("--inkscape", required=True)
    parser.add_argument("--source", default=DEFAULT_SOURCE)
    args = parser.parse_args()

    repo_root = args.repo_root.resolve()
    animation_name = validate_name(args.name)
    source = resolve_inside(repo_root, args.source)
    draft = resolve_inside(
        repo_root,
        "assets/characters/stickman_v001/source/poses/drafts/"
        f"stickman_v001_{animation_name}_keypose.svg",
    )
    preview = resolve_inside(
        repo_root,
        f"build/inkscape_character/ideation/{animation_name}/keypose.png",
    )

    if not source.is_file():
        raise FileNotFoundError(source)
    if draft.exists():
        raise FileExistsError(
            f"Draft already exists; edit it instead of overwriting it: {draft}"
        )

    tree = ET.parse(source)
    root = tree.getroot()
    title = root.find(f"{{{SVG_NAMESPACE}}}title")
    if title is not None:
        title.text = f"BTGame stickman v001 — {animation_name} key-pose draft"
    description = root.find(f"{{{SVG_NAMESPACE}}}desc")
    if description is not None:
        description.text = (
            "Inkscape-only draft for visual ideation. Do not integrate into "
            "Godot before explicit pose and vector-GIF approval."
        )

    draft.parent.mkdir(parents=True, exist_ok=True)
    tree.write(draft, encoding="utf-8", xml_declaration=True)
    run_inkscape(args.inkscape, draft, preview)

    print(
        "BTGAME_ANIMATION_IDEATION_OK "
        f"phase=inkscape_only animation={animation_name} "
        f"svg={draft.relative_to(repo_root)} preview={preview.relative_to(repo_root)}"
    )


if __name__ == "__main__":
    main()
