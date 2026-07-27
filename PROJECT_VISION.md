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
- Production-art workflow: a structured SVG remains editable in Inkscape; Inkscape CLI exports named transparent body parts; a versioned manifest maps each part and pivot onto the native Godot bones. Blender/GLB is retained only as an archived proof of concept on the `poc-blender` branch, not as the active character pipeline.
- `ANIMATION_WORKFLOW.md` is mandatory for every new character animation, including work resumed in a new conversation. Visual ideation stays exclusively in Inkscape until the key poses are explicitly approved; motion is then reviewed as a vector GIF generated from the shared rig and keyframes. Godot must not be launched before that GIF is explicitly approved.
- Current proven baseline: the player and enemies use a native, fully articulated prototype rig in `scenes/player/character_visual.tscn`. It includes shoulders, elbows, wrists, hips, knees, and ankles, and supports readable idle, walk, jump, fall, melee, dodge, archery, and bullet-time poses.
- Prototype responsibilities are deliberately split: `scripts/player/prototype_character_rig.gd` owns bones and poses, while `scripts/player/prototype_character_renderer.gd` draws a deliberately simple body-only mannequin. The renderer has no clothing, accessories, weapons, or effects; only the rear arm and rear leg use a second color for depth. `scenes/dev/character_animation_lab.tscn` displays all supported states together for rapid visual tuning.
- Several cut-out character integration tests were attempted with separated PNG body parts, but none was conclusive. Those experimental scripts, scenes, and generated parts were removed; no cut-out renderer should currently be considered validated or part of the active codebase.
- The stable swap seam is `scripts/player/character_visual.gd`, which exposes `play()`, `face()`, animation-speed control, and named attachment lookup to gameplay. Real cut-out art can replace the `Renderer` node while keeping the prototype rig and poses; a completely different production rig can replace both `Rig` and `Renderer` behind the same adapter.
- Current asset milestone: the combat-ready idle pose, its fast vector GIF,
  and its isolated Godot fidelity result have all been explicitly approved.
  Its fifteen parts, Near/Far convention, pivots, preview rig and shared
  keyframe JSON are the reference for later animations such as running,
  jumping and sliding. The production player/enemy renderer has not been
  replaced. The `btgame-asset-producer` owns the staged review workflow; the
  `skeleton-asset-integrator` wires fully approved art into production only
  after an explicit integration request.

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
- Character animation follows three strict human gates: approve the Inkscape
  key poses, approve the fast vector GIF, then approve the isolated Godot
  fidelity result. Approval is never inferred, and Godot is not an ideation
  tool.

## Anything else

- (none yet)
