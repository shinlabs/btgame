# btgame — Bullet-Time Godot Prototype

An early 2D action-game prototype built with Godot 4.7 to explore a bullet-time-centred game design and, just as importantly, a disciplined way of working with coding agents on unfamiliar technology.

![Eight-state prototype character motion lab](assets/concepts/prototype_character/motion_lab_preview.png)

> [Read the AI-assisted development learning journal](JOURNAL_IA.md) — it documents the prompts, review decisions, rejected implementations, verification methods, and limitations behind the repository.

## Why this repository exists

I am primarily a Node.js and TypeScript engineer. I use this project as a low-risk environment for learning Godot and GDScript while testing how coding agents can support development without taking ownership of engineering or product decisions.

The repository is intended to show the process as well as the result:

- work is divided into small, observable increments;
- agent output is reviewed as a proposal rather than accepted by default;
- visual and behavioural results are tested in the running project;
- unsuccessful experiments remain visible in the history or are discussed honestly;
- implemented features are kept distinct from design targets.

The game contains no AI model at runtime. Claude Code, Codex, and image-generation tools are development tools only.

## What to review

| Area | Why it is relevant |
| --- | --- |
| [Learning journal](JOURNAL_IA.md) | Evidence-based accounts of prompting, review, debugging, verification, and rejected work |
| [Project vision](PROJECT_VISION.md) | Product constraints and the boundary between the current prototype and the intended game |
| [Character visual façade](scripts/player/character_visual.gd) | Stable gameplay-facing API that keeps the prototype renderer replaceable |
| [Rig and pose controller](scripts/player/prototype_character_rig.gd) | Native `Skeleton2D`/`Bone2D` hierarchy and named animation states |
| [Procedural renderer](scripts/player/prototype_character_renderer.gd) | Temporary body renderer deliberately separated from rig and gameplay logic |
| [Animation lab](scenes/dev/character_animation_lab.tscn) | Side-by-side visual validation of eight character states |

## Current state

### Implemented

- Horizontal movement with keyboard and controller input
- Variable-height jumping, asymmetric gravity, coyote time, and jump buffering
- A bounded camera that follows the player through the level
- A native articulated character rig with idle, walk, jump, fall, melee, dodge, archery, and bullet-time poses
- A replaceable procedural character renderer
- A nine-zone tutorial layout used as a spatial and design scaffold
- A standalone Python renderer for faster visual iteration outside Godot

### Not implemented yet

- The actual bullet-time system
- Combat, archery, dodge, projectiles, and enemy behaviour
- Production cut-out character art
- Touch controls
- Validated browser and mobile exports
- A complete playable level or release-ready build

The melee, dodge, archery, and bullet-time states shown in the motion lab are pose prototypes, not completed gameplay mechanics.

## Architecture

Gameplay talks to `CharacterVisual`, a small façade exposing named animation, facing direction, animation speed, and attachment lookup. Behind that boundary:

```text
Player / gameplay
       |
       v
CharacterVisual
       |
       +-- PrototypeCharacterRig       bones and poses
       |
       +-- PrototypeCharacterRenderer  temporary body drawing
```

This allows the temporary renderer to be replaced by cut-out art without changing player movement. If necessary, both the rig and renderer can later be replaced while preserving the gameplay-facing API.

## Run locally

### Requirements

- [Godot Engine 4.7](https://godotengine.org/)
- Python 3 with Pillow only if you want to use the optional offline renderer

### Start the prototype

Open `project.godot` in Godot and run the project, or use:

```shell
godot --path .
```

### Controls

| Action | Keyboard | Xbox-style controller |
| --- | --- | --- |
| Move | Left / Right arrow | Left stick |
| Jump | Space | X button |

### Inspect the animation lab

Open and run:

```text
scenes/dev/character_animation_lab.tscn
```

To render the current idle character without starting Godot:

```shell
python tools/render_prototype_character.py
```

## Repository map

```text
assets/    generated concepts, retained source art, and comparison renders
scenes/    main, level, player, environment, and development scenes
scripts/   gameplay, camera, environment, rig, and renderer code
tools/     offline visual-iteration utilities
.claude/   project-local Claude Code agents and hooks
.codex/    project-local Codex agents and hooks
```

## Portfolio notice

This repository is published for portfolio review only. All rights reserved. No permission is granted to use, copy, modify, or redistribute its source code or assets.
