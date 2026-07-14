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
- Character/enemy animation: **decided against DragonBones** (investigated and found to be in a rebrand/uncertain-maintenance state as "LoongBones", mixed community reports on compatibility). Rigging is done natively in Godot instead: `Skeleton2D`/`Bone2D` (already in place for the placeholder stick-figure) with cut-out art (separate PNG per body part, sourced free/cheap or self-made) attached as `Sprite2D` children on the matching bones — no external rigging tool, no import/export bridge to maintain. First full integration done with Moonstar2D's free "Skeleton Army" demo character; reference implementation lives in `scripts/player/cutout_sprite_visual.gd` + `scenes/player/character_visual_cutout_test.tscn`. The `skeleton-asset-integrator` agent (`.claude/agents/skeleton-asset-integrator.md`) encodes the integration workflow and known pitfalls for doing this again with new art.
- Posing/animation logic (`skeleton_stick_figure.gd`) stays separate from rendering (`stick_figure_visual.gd` / `cutout_sprite_visual.gd`) — this is the swap seam, and it's already proven to work across two different renderers on the same rig.

## Phase details

- No further detail captured yet beyond the three named phases (combat, chase, archery) and the shared bullet-time core.

## Bullet-time mechanic

- Bullet time slows everything, but not uniformly: player + player projectiles run at roughly real-time / 2, while enemies + enemy projectiles run at roughly real-time / 10. This keeps the player feeling comparatively fast/sharp (the classic "you are still quick, the world is molasses" read) while giving enough real-time window to aim, dodge, or land a hit. Exact ratios are a starting point, tune by feel.
- Jump physics stay snappy on their own (asymmetric gravity: falling faster than rising) — bullet time itself is what creates the window for mid-air actions (e.g. jump → trigger bullet time near the apex → draw bow and shoot, or dodge an incoming arrow → resume/land), not a floaty base jump. The two concerns are deliberately decoupled: tune the jump for good feel outside bullet time, let the time-scale do the work of stretching a moment for in-air actions.

## Development process

- User works iteratively: states the overall target vision first, then implements one small step at a time.
- Don't build whole systems in one pass.

## Anything else

- (none yet)
