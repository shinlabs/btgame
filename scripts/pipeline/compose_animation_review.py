"""Concatenate existing animation GIFs into one review sequence."""

from __future__ import annotations

import argparse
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
    parser.add_argument("--clip", action="append", required=True)
    parser.add_argument("--output", required=True)
    parser.add_argument("--duration-ms", type=int, default=42)
    args = parser.parse_args()

    repo_root = args.repo_root.resolve()
    output = resolve_inside(repo_root, args.output)
    frames: list[Image.Image] = []

    for clip_value in args.clip:
        clip = resolve_inside(repo_root, clip_value)
        if not clip.is_file():
            raise FileNotFoundError(clip)
        with Image.open(clip) as image:
            for frame_index in range(image.n_frames):
                image.seek(frame_index)
                frames.append(image.convert("RGBA"))

    if len(frames) < 2:
        raise RuntimeError("Review sequence needs at least two frames")

    output.parent.mkdir(parents=True, exist_ok=True)
    first, *rest = frames
    first.save(
        output,
        save_all=True,
        append_images=rest,
        duration=max(args.duration_ms, 1),
        loop=0,
        disposal=2,
        optimize=False,
    )

    with Image.open(output) as result:
        if result.n_frames != len(frames):
            raise RuntimeError(
                f"GIF frame count mismatch: {result.n_frames}, expected {len(frames)}"
            )

    print(
        "BTGAME_ANIMATION_REVIEW_OK "
        f"clips={len(args.clip)} frames={len(frames)} "
        f"output={output.relative_to(repo_root)}"
    )


if __name__ == "__main__":
    main()
