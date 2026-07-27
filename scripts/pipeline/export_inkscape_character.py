"""Export a structured Inkscape character into Godot-ready 2D textures."""

from __future__ import annotations

import argparse
import json
import subprocess
from pathlib import Path

from PIL import Image


def resolve_inside(repo_root: Path, value: str) -> Path:
    path = (repo_root / value).resolve()
    try:
        path.relative_to(repo_root)
    except ValueError as exc:
        raise ValueError(f"Path outside repository: {path}") from exc
    return path


def load_manifest(repo_root: Path, manifest_value: str) -> tuple[Path, dict]:
    manifest_path = resolve_inside(repo_root, manifest_value)
    if not manifest_path.is_file():
        raise FileNotFoundError(f"Character manifest not found: {manifest_path}")

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if manifest.get("schema_version") != 1:
        raise ValueError("Unsupported character manifest schema")
    if not manifest.get("parts"):
        raise ValueError("Character manifest has no parts")
    return manifest_path, manifest


def run_inkscape(inkscape: str, arguments: list[str]) -> subprocess.CompletedProcess[str]:
    command = [inkscape, *arguments]
    result = subprocess.run(
        command,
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
        raise RuntimeError(
            f"Inkscape failed with code {result.returncode}: {' '.join(command)}\n{details}"
        )
    return result


def query_ids(inkscape: str, source_svg: Path) -> set[str]:
    result = run_inkscape(inkscape, [str(source_svg), "--query-all"])
    ids: set[str] = set()
    for line in result.stdout.splitlines():
        object_id, separator, _rest = line.partition(",")
        if separator:
            ids.add(object_id)
    return ids


def export_png(
    inkscape: str,
    source_svg: Path,
    output_path: Path,
    width: int,
    height: int,
    object_id: str | None = None,
    review_background: str | None = None,
) -> None:
    output_path.parent.mkdir(parents=True, exist_ok=True)
    arguments = [
        str(source_svg),
        "--export-type=png",
        "--export-area-page",
        f"--export-width={width}",
        f"--export-height={height}",
        f"--export-filename={output_path}",
    ]
    if review_background:
        arguments.extend(
            [
                f"--export-background={review_background}",
                "--export-background-opacity=255",
            ]
        )
    else:
        arguments.append("--export-background-opacity=0")
    if object_id:
        arguments.extend([f"--export-id={object_id}", "--export-id-only"])

    run_inkscape(inkscape, arguments)
    validate_png(output_path, width, height)


def validate_png(output_path: Path, width: int, height: int) -> None:
    if not output_path.is_file() or output_path.stat().st_size == 0:
        raise RuntimeError(f"Inkscape output missing or empty: {output_path}")

    with Image.open(output_path) as image:
        if image.size != (width, height):
            raise RuntimeError(
                f"Unexpected texture size for {output_path}: {image.size}, "
                f"expected {(width, height)}"
            )


def export_parts(
    inkscape: str,
    source_svg: Path,
    generated_root: Path,
    parts: list[dict],
    width: int,
    height: int,
) -> list[Path]:
    actions = [
        "export-type:png",
        "export-area-page",
        f"export-width:{width}",
        f"export-height:{height}",
        "export-background-opacity:0",
        "export-id-only",
    ]
    output_paths: list[Path] = []
    for part in parts:
        output_path = generated_root / "parts" / part["file"]
        output_path.parent.mkdir(parents=True, exist_ok=True)
        output_paths.append(output_path)
        actions.extend(
            [
                f"export-id:{part['id']}",
                f"export-filename:{output_path.as_posix()}",
                "export-do",
            ]
        )

    run_inkscape(
        inkscape,
        [
            str(source_svg),
            f"--actions={';'.join(actions)}",
        ],
    )
    for output_path in output_paths:
        validate_png(output_path, width, height)
    return output_paths


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--repo-root", type=Path, required=True)
    parser.add_argument("--manifest", required=True)
    parser.add_argument("--inkscape", required=True)
    parser.add_argument(
        "--report",
        default="build/inkscape_character/export_report.json",
    )
    args = parser.parse_args()

    repo_root = args.repo_root.resolve()
    manifest_path, manifest = load_manifest(repo_root, args.manifest)
    source_svg = resolve_inside(repo_root, manifest["source_svg"])
    generated_root = resolve_inside(repo_root, manifest["generated_root"])
    report_path = resolve_inside(repo_root, args.report)

    if not source_svg.is_file():
        raise FileNotFoundError(f"Inkscape source not found: {source_svg}")

    canvas = manifest["canvas"]
    width = int(canvas["width"])
    height = int(canvas["height"])
    if width <= 0 or height <= 0:
        raise ValueError("Canvas dimensions must be positive")

    known_ids = query_ids(args.inkscape, source_svg)
    requested_ids = {part["id"] for part in manifest["parts"]}
    missing_ids = sorted(requested_ids - known_ids)
    if missing_ids:
        raise ValueError(f"SVG groups missing from Inkscape source: {missing_ids}")

    preview_path = generated_root / manifest["source_preview"]
    export_png(
        args.inkscape,
        source_svg,
        preview_path,
        width,
        height,
        review_background="#111722",
    )

    part_paths = export_parts(
        args.inkscape,
        source_svg,
        generated_root,
        manifest["parts"],
        width,
        height,
    )
    exported_parts = []
    for part, part_path in zip(manifest["parts"], part_paths, strict=True):
        exported_parts.append(
            {
                "id": part["id"],
                "file": str(part_path.relative_to(repo_root)).replace("\\", "/"),
                "bytes": part_path.stat().st_size,
            }
        )

    report = {
        "status": "ok",
        "character": manifest["name"],
        "manifest": str(manifest_path.relative_to(repo_root)).replace("\\", "/"),
        "source_svg": str(source_svg.relative_to(repo_root)).replace("\\", "/"),
        "source_preview": str(preview_path.relative_to(repo_root)).replace("\\", "/"),
        "canvas": [width, height],
        "part_count": len(exported_parts),
        "parts": exported_parts,
    }
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(
        json.dumps(report, indent=2, ensure_ascii=False),
        encoding="utf-8",
    )

    print(
        "BTGAME_INKSCAPE_EXPORT_OK "
        f"character={manifest['name']} parts={len(exported_parts)}"
    )
    print(report_path)


if __name__ == "__main__":
    main()
