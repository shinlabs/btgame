# Environment Asset Conventions

This is the lightweight baseline for the first ChatGPT-generated environment
assets. It is deliberately not a complete production pipeline. The first
approved environment integration must provide measurements and visual evidence
before these defaults become stricter or an environment-specific agent is
created.

## Scope and ownership

- Keep exploratory candidates under `assets/concepts/environment/<set>/`.
- Put only approved, game-ready images under
  `assets/generated/environment/<set>/`.
- Keep environment scenes and placement logic under `scenes/environment/` and
  `scripts/environment/`; generated images must not contain gameplay logic.
- Preserve the procedural placeholder until the replacement has passed the
  checks below. Prefer a texture/resource swap point over changes to gameplay,
  collisions, or level flow.

## Classify before importing

Every approved image must be identified as one of these categories. The
category determines the starting import profile; observed rendering and target
measurements may justify an explicit exception.

| Category | Filter | Mipmaps | Required checks |
| --- | --- | --- | --- |
| Illustrated background | Linear | Enable when scaled down or viewed at multiple zoom levels | Framing, scaling, memory and Web download size |
| Repeating ground or wall tile | Linear by default | Enable when minified | Seamless edges, repetition and camera movement |
| Foreground or transparent prop | Linear | Enable only when materially minified | Alpha fringe, pivot, occlusion and memory |
| Deliberate pixel art | Nearest | Disabled by default | Integer scaling and consistency with the chosen art direction |

Do not select nearest filtering merely because an image has a low resolution.
Do not enable mipmaps mechanically: they improve minification but consume
additional memory. Decide from the asset's actual scale and camera use.

## Godot import and scene rules

- Configure compression, mipmaps, alpha-border fixing and size limits through
  Godot's Import dock. Commit the resulting `.import` sidecar; never edit files
  under `.godot/imported/`.
- Load project assets as Godot resources with `preload()`, `load()`, or
  `ResourceLoader`. Do not reconstruct imported project textures at runtime
  with `Image.load_from_file()` and `ImageTexture.create_from_image()`.
- Set filtering and repetition at the scene boundary that owns the visual. Do
  not scatter unrelated per-frame or gameplay-dependent texture overrides.
- Repeating art must use one repeated visual region where practical, not
  hundreds of duplicated `Sprite2D` nodes.

Example for a repeating illustrated tile:

```gdscript
extends Sprite2D

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	region_enabled = true
```

Avoid bypassing the importer for a project asset:

```gdscript
# Don't do this for res:// production textures.
var image := Image.load_from_file("res://assets/generated/environment/ground.png")
texture = ImageTexture.create_from_image(image)
```

## First-integration gate

Before replacing a placeholder in production, capture and record:

1. The source path, approved generated path, category and intended scene use.
2. A visual check at the reference 1280×720 viewport and at one wider aspect.
3. Camera-motion and zoom checks where the scene permits them.
4. Seam and repetition checks for tiles; alpha-edge checks for transparent art.
5. A browser export check and one representative smartphone check.
6. The asset dimensions, file size, import profile, and material change in Web
   download size or runtime texture memory when measurable.
7. Confirmation that replacing the texture did not require gameplay or
   collision changes.

If the first approved integration reveals different needs, update this file
from that evidence. Only then consider creating an environment asset agent from
the proven workflow.
