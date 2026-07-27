"""Assemble Godot capture frames into the character's review GIF."""

from __future__ import annotations

import argparse
import json
from pathlib import Path

from PIL import Image


def resolve_inside(repo_root: Path, value: str) -> Path:
    path = (repo_root / value).resolve()
    try:
        path.relative_to(repo_root)
    except ValueError as exc:
        raise ValueError(f"Path outside repository: {path}") from exc
    return path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-root", type=Path, required=True)
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--frames", required=True)
    parser.add_argument("--duration-ms", type=int, default=42)
    parser.add_argument("--output")
    args = parser.parse_args()

    repo_root = args.repo_root.resolve()
    manifest_path = resolve_inside(repo_root, args.manifest)
    frames_dir = resolve_inside(repo_root, args.frames)
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if args.output:
        output_path = resolve_inside(repo_root, args.output)
    else:
        output_path = (
            resolve_inside(repo_root, manifest["generated_root"])
            / manifest["animation_preview"]
        )

    frame_paths = sorted(frames_dir.glob("frame_*.png"))
    if len(frame_paths) < 2:
        raise RuntimeError(f"Not enough capture frames in {frames_dir}")

    frames: list[Image.Image] = []
    for path in frame_paths:
        with Image.open(path) as image:
            frames.append(image.convert("RGBA"))

    output_path.parent.mkdir(parents=True, exist_ok=True)
    first, *rest = frames
    first.save(
        output_path,
        save_all=True,
        append_images=rest,
        duration=max(args.duration_ms, 1),
        loop=0,
        disposal=2,
        optimize=False,
    )

    if not output_path.is_file() or output_path.stat().st_size == 0:
        raise RuntimeError(f"GIF output missing or empty: {output_path}")

    print(
        "BTGAME_GIF_OK "
        f"frames={len(frames)} output={output_path.relative_to(repo_root)}"
    )


if __name__ == "__main__":
    main()
