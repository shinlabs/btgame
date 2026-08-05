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

- Environment art: generated via ChatGPT (static images/sprites), replacing current procedural placeholders. `ENVIRONMENT_ASSET_CONVENTIONS.md` defines the lightweight import and validation baseline; the first approved environment integration must calibrate it before any specialized environment agent is created.
- Character/enemy animation: **decided against DragonBones** (investigated and found to be in a rebrand/uncertain-maintenance state as "LoongBones", mixed community reports on compatibility). The intended direction is a native Godot rig using `Skeleton2D`/`Bone2D`, avoiding an external rigging tool and import/export bridge.
- Production-art workflow: a structured SVG remains editable in Inkscape; Inkscape CLI exports named transparent body parts; a versioned manifest maps each part and pivot onto the native Godot bones. Blender/GLB is retained only as an archived proof of concept on the `poc-blender` branch, not as the active character pipeline.
- `ANIMATION_WORKFLOW.md` is mandatory for every new character animation, including work resumed in a new conversation. The default path keeps visual ideation in Inkscape until the key poses are explicitly approved, then reviews motion as a vector GIF before Godot. The user may explicitly start at a later phase when reusing an already validated, versioned artifact from `master`; the agent must record its commit/path provenance, reuse the prior validation without pretending to repeat it, and return to the earliest affected phase if new visual or motion content is introduced.
- Current production baseline: the player and enemies currently display the
  same approved fifteen-part Inkscape cut-out, but through independent visual
  scenes and independent collision profiles. The shared rendering machinery is
  generic; future enemy anatomy, animation and gameplay must not depend on the
  player scene. Approved animation JSON files remain the authoring and review
  source. The player production rig converts them into a versioned native
  `AnimationLibrary` and plays `idle`, `jump_idle`, `jump_run` and
  `run_level1` with `AnimationPlayer`;
  the direct JSON reader is isolated to the fidelity laboratory. The former
  procedural mannequin and its rejected walk/jump/fall/combat poses have been
  removed.
- Locomotion and rendering are deliberately independent. The player can move
  left, move right and jump. A jump initiated without horizontal input now
  plays the approved `jump_idle` animation and returns to idle on contact;
  moving takeoffs return to idle until a separate running-jump animation passes
  the canonical review workflow. Ground movement plays the approved
  `run_level1` cycle. The authored root translation is used by the isolated
  animation lab only; production movement keeps the physics body as the sole
  owner of locomotion trajectories.
- The player now carries the approved prototype bow on the back during idle,
  running and both jump animations. The back-facing bow uses a dedicated,
  perspective-compressed Inkscape variant attached to `Hips/Spine` behind the
  fifteen body parts; enemies remain unchanged. A separate hand-facing bow
  variant is retained for the future draw/equip transition.
- The stable gameplay seam remains `scripts/player/character_visual.gd`, which
  exposes `play()`, `face()`, animation-speed control and named attachments.
  Future approved animations extend the manifest and generated native
  `AnimationLibrary` without rewriting movement, collisions or gameplay.
- Current asset milestone: the combat-ready idle, stationary jump and first
  running-speed poses,
  their vector GIFs, and their isolated Godot fidelity results have all been
  explicitly approved.
  Its fifteen parts, Near/Far convention, pivots, preview rig and shared
  keyframe JSON are the reference for later animations such as running and
  sliding. The stationary jump deliberately keeps arm motion restrained so
  later airborne sword and bow tracks can control the upper body. The shared
  renderer and animation library are wired into the production player; enemies
  continue to use idle. The `btgame-asset-producer` owns the staged review
  workflow; the `skeleton-asset-integrator` wires later fully approved
  animations into production only after an explicit integration request.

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
