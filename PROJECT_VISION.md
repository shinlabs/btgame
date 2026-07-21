# btgame — Project Vision

This document is the canonical, evolving statement of the game vision for btgame. It is refined collaboratively across sessions. Keep entries concise — this is a reference doc, not a transcript.

## Core pillar

- **Bullet time** is the central mechanic, explored across multiple gameplay phases: hand-to-hand combat, chase/pursuit sequences, and archery at moving targets.
- Each phase shares the bullet-time core but can have phase-specific interactions.

## Platforms

- Target platforms: browser AND smartphone, cross-platform from day one.
- Export targets, input handling, and UI must account for both touch and desktop/browser input.

## Design intent

- Goal is jubilation/satisfaction ("sentiment jubilatoire") through accessible, low-skill-floor mechanics.
- Explicitly NOT a hardcore/niche design.
- Prioritize feel/feedback (slow-mo juice, camera work, hit feedback) over deep skill systems.

## Asset pipeline (prototyping phase)

- Environment art: generated via ChatGPT (static images/sprites), replacing current procedural placeholders.
- Character/enemy animation: **decided against DragonBones** (investigated and found to be in a rebrand/uncertain-maintenance state as "LoongBones", mixed community reports on compatibility). The intended direction is a native Godot rig using `Skeleton2D`/`Bone2D`, avoiding an external rigging tool and import/export bridge.
- Current proven baseline: the player and enemies use the native placeholder stick-figure rig in `scenes/player/character_visual.tscn`, with procedural posing and drawing handled by `scripts/player/skeleton_stick_figure.gd`.
- Several cut-out character integration tests were attempted with separated PNG body parts, but none was conclusive. Those experimental scripts, scenes, and generated parts were removed; no cut-out renderer should currently be considered validated or part of the active codebase.
- The stable swap seam is `scripts/player/character_visual.gd`, which exposes the small `play()` / `face()` interface used by gameplay. A future visual implementation should preserve that interface so the rendering can change without rewriting player or enemy logic.
- Next asset milestone: select or create one suitable cut-out character, integrate it on the native rig, and validate idle/walk animation and in-game readability before treating the pipeline as established. The `skeleton-asset-integrator` agent (`.claude/agents/skeleton-asset-integrator.md`) remains a workflow guide, not proof that an integration has succeeded.

## Phase details

- `level_00_tutorial.tscn` currently lays out nine labelled encounter zones covering melee, archery, sliding, dodging/backstabs, and later bullet-time variants of those ideas.
- These zones are a spatial/design scaffold only: most associated mechanics are not implemented or validated yet, and their order or contents may change as each interaction is prototyped.
- The broader game structure remains centred on the three main families named above: combat, chase/pursuit, and archery, all tied together by bullet time.

## Bullet-time mechanic

- Bullet time slows everything, but not uniformly: player + player projectiles run at roughly real-time / 2, while enemies + enemy projectiles run at roughly real-time / 10. This keeps the player feeling comparatively fast/sharp (the classic "you are still quick, the world is molasses" read) while giving enough real-time window to aim, dodge, or land a hit. Exact ratios are a starting point, tune by feel.
- Jump physics stay snappy on their own (asymmetric gravity: falling faster than rising) — bullet time itself is what creates the window for mid-air actions (e.g. jump → trigger bullet time near the apex → draw bow and shoot, or dodge an incoming arrow → resume/land), not a floaty base jump. The two concerns are deliberately decoupled: tune the jump for good feel outside bullet time, let the time-scale do the work of stretching a moment for in-air actions.

## Development process

- User works iteratively: states the overall target vision first, then implements one small step at a time.
- Don't build whole systems in one pass.

## Anything else

- (none yet)
