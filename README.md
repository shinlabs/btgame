# btgame — Bullet-Time Godot Prototype

An early 2D action-game prototype built with Godot 4.7 to explore a bullet-time-centred game design and, just as importantly, a disciplined way of working with coding agents on unfamiliar technology.

| Idle | Jump from idle | Run |
| --- | --- | --- |
| ![Combat idle animation rendered in Godot](assets/generated/characters/stickman_v001/combat/previews/idle_combat_godot.gif) | ![Jump from idle animation rendered in Godot](assets/generated/characters/stickman_v001/combat/previews/jump_idle_godot.gif) | ![Run animation rendered in Godot](assets/generated/characters/stickman_v001/combat/previews/run_level1_godot.gif) |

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
| [Production animation rig](scripts/player/native_cutout_rig.gd) | Native `Skeleton2D`/`Bone2D` hierarchy played by `AnimationPlayer` |
| [JSON fidelity rig](scripts/player/keyframed_cutout_rig.gd) | Isolated reader used before native production conversion |
| [Cut-out renderer](scripts/player/cutout_character_renderer.gd) | Manifest-driven Inkscape body-part attachment kept separate from gameplay |
| [Animation lab](scenes/dev/stickman_animation_lab.tscn) | Isolated Godot fidelity review after vector approval |
| [Inkscape pipeline](scripts/pipeline/pipeline_smoke_test.md) | Structured SVG export, cut-out rig validation, slow-motion check, and review GIF |

## Current state

### Implemented

- Horizontal movement with keyboard and controller input
- Variable-height jumping, asymmetric gravity, coyote time, and jump buffering
- A bounded camera that follows the player through the level
- An approved native articulated cut-out rig playing the shared `idle_combat` keyframes
- Independent player and enemy visual scenes and collision profiles
- An automated Inkscape CLI → vector GIF → Godot `Skeleton2D` fidelity pipeline
- A nine-zone tutorial layout used as a spatial and design scaffold
- A standalone Python renderer for faster visual iteration outside Godot

### Not implemented yet

- The actual bullet-time system
- Combat, archery, dodge, projectiles, and enemy behaviour
- Additional approved locomotion and action animations
- Touch controls
- Validated browser and mobile exports
- A complete playable level or release-ready build

The production character uses approved native `idle`, stationary `jump_idle`,
running `jump_run`, and first-speed `run_level1` animations. Ground movement
plays `run_level1`; a jump selects the matching idle or running launch and
returns to the grounded animation selected by the current movement input.

## Architecture

Gameplay talks to `CharacterVisual`, a small façade exposing named animation, facing direction, animation speed, and attachment lookup. Behind that boundary:

```text
Player gameplay                  Enemy gameplay
       |                                |
       v                                v
Player CharacterVisual          Enemy CharacterVisual
       |                                |
       +-- NativeCutoutRig              +-- independent rig
       +-- AnimationPlayer              |
       +-- CutoutCharacterRenderer      +-- independent renderer
```

The two actors currently reuse the same approved stickman art and generic
rendering scripts, but they own separate visual scenes and collision profiles.
Either anatomy can therefore diverge without coupling enemy gameplay to the
player scene.

## Run locally

### Requirements

- [Godot Engine 4.7](https://godotengine.org/)
- [Inkscape 1.4](https://inkscape.org/) for the automated cut-out asset pipeline
- Python 3 with Pillow for GIF generation and the optional offline renderer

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
scenes/dev/stickman_animation_lab.tscn
```

### Start an isolated gameplay iteration

Copy the fixed-arena template, then run the copy as the current scene:

```text
scenes/dev/templates/fixed_arena.tscn
```

The template and the recommended one-worktree-per-conversation workflow are
documented in [the development-scene guide](scenes/dev/templates/README.md).
When starting a parallel iteration in Codex Desktop, select **Worktree** before
sending the first prompt; project-level agent guidance then keeps the
experiment inside that checkout.

### Test the Inkscape cut-out pipeline

From Git Bash:

```shell
bash scripts/pipeline/setup_local.sh
bash scripts/pipeline/smoke_test.sh --export-only
bash scripts/pipeline/smoke_test.sh --capture-gif
```

The first command produces an Inkscape-source preview for human review. The
second path imports the separated parts into the native Godot rig, validates
the approved shared animation at slow speed, and produces a GIF. Production
player and enemy scenes remain unchanged until that isolated result is
accepted.

To render the current idle character without starting Godot:

```shell
python tools/render_prototype_character.py
```

## Repository map

```text
assets/    generated concepts, Inkscape character sources, exports, and comparison renders
scenes/    main, level, player, environment, and development scenes
scripts/   gameplay, camera, environment, rig, and renderer code
tools/     offline visual-iteration utilities
.claude/   project-local Claude Code agents and hooks
.codex/    project-local Codex agents and hooks
```

## Portfolio notice

This repository is published for portfolio review only. All rights reserved. No permission is granted to use, copy, modify, or redistribute its source code or assets.
