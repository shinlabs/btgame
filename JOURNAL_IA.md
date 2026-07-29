# AI-Assisted Development — Learning Journal

I am a Node.js and TypeScript engineer with experience across full-stack development, architecture, security, CRM, and AI applications. I use this small Godot game as a low-risk sandbox for learning how to work with coding agents on unfamiliar technology while retaining responsibility for the design and the result.

This journal is about using Claude Code, Codex, and image-generation tools to build software. The game does not embed an AI model at runtime. Generated images and model-selection advice are inputs to the development process, not product features.

## Working principles

- I start with a bounded task and provide the broader product constraint separately. I prefer short implementation and review loops over asking an agent to build a complete system in one pass.
- I treat agent output as a proposal. I inspect the code and rendered behavior, challenge assumptions, and reject technically functional work when it does not meet the intended behavior or visual standard.
- I verify at the appropriate boundary: running the Godot project, testing with a controller, comparing screenshots, reviewing diffs, or checking hook state and cleanup logic.
- I use small commits as checkpoints. This makes regressions easier to isolate and unsuccessful experiments easier to remove or keep recoverable.
- I keep elevated permissions deliberate and temporary. Sensitive operations such as production deployment and credential-related work remain outside this convenience mechanism by policy.
- I introduce specialized agents manually before considering automation. A documentation assistant prepares an initial draft from development notes and repository context; I review and revise every entry so that it accurately reflects the technical decisions, limitations, and lessons learned.

## Recommended entries for reviewers

- Correcting generated rig design and validating real input
- Using specialized agents without delegating decisions
- Scoping permission elevation with lifecycle hooks
- Rejecting a technically working visual integration

## Learning entries

## 2026-06-25 — Turning a product vision into bounded increments

### Context

I described a cross-platform game centred on bullet time, but deliberately asked for a much smaller first deliverable: a geometric character moving through a simple 2D scene. This separated the long-term constraint from the immediate implementation.

### How I used Claude Code

Claude Code created the initial player, scene, and procedural background. I then narrowed the behavior through successive requests: the player should start idle, only a cloud should move, and scene responsibilities should be separated into player, environment, and camera modules.

### My review and decision

I did not accept the first behavior unchanged. I reported that the player and platform were still moving, corrected the cloud direction, and later requested a structural refactor when the main and player scenes accumulated unrelated responsibilities.

### Verification

I checked each behavior in the running project before moving on. The Git history records the accepted minimal slice first, then the idle-state correction and the separation-of-concerns refactor.

### Evidence

- Commits: `eb92434`, `728a36e`, `3590069`
- Files: [player controller](scripts/player/player.gd), [main scene](scenes/main.tscn), [cloud behavior](scripts/environment/cloud.gd)

### Takeaway

A broad vision is useful context, but a small observable slice gives both the developer and the agent a clearer acceptance boundary.

## 2026-07-03 — Debugging a camera from observable states

### Context

The first camera changes relied on offsets and did not match the platforming behavior I wanted. I needed the player to begin near the left edge, move toward the centre as the camera started following, and eventually move toward the right edge when the camera reached the level boundary.

### How I used Claude Code

I described those three screen states instead of prescribing an implementation. Claude Code translated them into viewport-derived camera bounds and later replaced smoothing behavior that caused the player and platform to slide after input stopped.

### My review and decision

I rejected the offset-based approach and supplied a more precise behavioral model. On a later playtest, I reported the centre-crossing and post-stop drift rather than trying to patch the coordinates myself.

### Verification

The changes were isolated in the camera script across three small fixes: horizontal start, vertical framing, and clamped following. I manually confirmed the final correction before asking for movement in both directions.

### Evidence

- Commits: `2ddb60b`, `175544c`, `70e867e`
- File: [bounded camera controller](scripts/camera/game_camera.gd)

### Takeaway

For UI, camera, and interaction bugs, a sequence of visible states can be more useful to an agent than an implementation guess.

## 2026-07-04 — Selecting an image model by describing failure modes

### Context

I was assembling a local ComfyUI workflow for visual assets. The first model produced results I considered unsatisfactory, and random model switching would not have given me a clear evaluation method.

### How I used Claude Code

I described what was wrong and what I wanted to avoid. Claude used those constraints to recommend another model available from Hugging Face, which I then tried in the local workflow.

### My review and decision

I treated the recommendation as a candidate, not as a validated asset pipeline. The repository does not contain the ComfyUI workflow, model files, a comparison set, or a recorded final model decision, so I do not claim a measured improvement here.

### Verification

The durable evidence is limited to the journal update made at the time. No generated game asset in the repository can be attributed to this experiment with confidence.

### Evidence

- Commit: `083965f`
- File history: [learning journal](JOURNAL_IA.md)

### Takeaway

Failure-mode descriptions can make tool selection more directed, but recommendations still need a recorded comparison before they become an engineering decision.

## 2026-07-13 — Correcting generated rig design and validating real input

### Context

I asked Claude Code to replace the geometric body with a simple articulated prototype and to support an idle three-quarter pose. The first implementation started changing bone positions directly in the scene.

### How I used Claude Code

I interrupted that approach and asked to keep a neutral bind pose, with the three-quarter stance calculated by a posing function. Claude moved the rotations into named pose data, added procedural walking, and separated near and far limbs by colour. It then connected horizontal movement to an Xbox controller.

### My review and decision

The important correction was architectural: pose state should not be baked into the skeleton’s base coordinates. I also questioned the proposed arm placement, accepted it only as a temporary prototype choice, and specified the depth cue for front and rear limbs.

### Verification

I tested the controller myself and confirmed that releasing the stick returned the character to idle. The accepted implementation was split into small commits for the rig, pose, walk cycle, and input binding.

### Evidence

- Commits: `1adce81`, `888c4bd`, `9fa05d7`, `9eaed98`
- Files: [character scene](scenes/player/character_visual.tscn), [input and locomotion](scripts/player/player.gd)

### Takeaway

Knowing the engine’s invariants makes review materially better: generated coordinates may look plausible while weakening the distinction between bind data and runtime state.

## 2026-07-13 — Using specialized agents without delegating decisions

### Context

Recurring architecture and documentation tasks were beginning to compete with feature work. I wanted reusable context without assuming that an agent should run automatically or make final decisions.

### How I used Claude Code

I created an architecture reviewer grounded in `PROJECT_VISION.md` and a journal assistant grounded in repository history. The architecture reviewer identified the visual swap boundary, missing bullet-time control, input limitations, and the need for a seamless ground-art strategy.

### My review and decision

I declined its keyboard-binding recommendation at that stage and asked it to explain ground tiling instead. I accepted only the asset-ready texture fallback and matching collision-height change. I also kept both agents manually invoked. The next day I removed a separate agent-directory helper because the existing agent picker already covered that function.

### Verification

The reviewer definition, vision document, and ground-loading fallback are versioned. The redundant helper’s removal is a separate commit, making the rejected automation visible rather than rewriting the history.

### Evidence

- Commits: `04b9deb`, `21966e5`, `ae842b7`
- Files: [architecture reviewer](.claude/agents/godot-architecture-reviewer.md), [project vision](PROJECT_VISION.md), [ground renderer](scripts/environment/ground_pattern.gd)

### Takeaway

Specialization improves context reuse, but usefulness depends on selective adoption and removing workflow components that do not earn their maintenance cost.

## 2026-07-14 — Tuning movement through playtest feedback

### Context

Claude Code had scaffolded nine tutorial encounter zones, but most combat and bullet-time mechanics were still labels and placeholders. Jumping was the first interaction needed to traverse and evaluate that space.

### How I used Claude Code

The agent added jumping, controller and keyboard actions, asymmetric gravity, variable jump height, coyote time, and jump buffering. These were proposed as tunable movement primitives rather than as a claim that a complete bullet-time system existed.

### My review and decision

I corrected the controller mapping from stick-up to the Xbox X button, reported that the first jump felt weightless, and explained the planned mid-air bullet-time sequences. I also challenged where the suggested reference values came from. After playtesting, I accepted the variable-height and faster-fall compromise as a temporary baseline, then added keyboard controls for easier testing.

### Verification

The accepted values and input actions are versioned in the player script and project configuration. The tutorial scene records the nine-zone scaffold, while the codebase still makes clear that the associated combat mechanics are not implemented.

### Evidence

- Commits: `a1ba969`, `24592b7`, `ac05353`
- Files: [movement implementation](scripts/player/player.gd), [input map](project.godot), [tutorial scaffold](scenes/levels/level_00_tutorial.tscn)

### Takeaway

Reference-game language can accelerate tuning, but runtime feel and project-specific constraints must decide which parameters survive.

## 2026-07-18 — Rejecting a technically working visual integration

### Context

I chose a native Godot skeletal path and created a specialist agent to attach separated body-part art to it. The goal was not only correct joints and loading, but a prototype that was comfortable to look at during repeated gameplay testing.

### How I used Claude Code

The specialist produced a cut-out mannequin, test scenes, a screenshot harness, and separate idle and walk renders. Its technical report found connected joints and no missing parts, and the integration could be wired into the player and enemy scenes.

### My review and decision

I rejected the result after seeing it in context: it was technically coherent but the proportions and overall visual read still felt wrong. I asked to clean the experiment while preserving the source image, then changed the integration rule: measure the artwork first, adapt the skeleton to those proportions, and apply one uniform scale instead of stretching parts to an inherited rig.

### Verification

The rejected integration was removed from the active codebase rather than presented as a successful milestone. Its lasting outcome is captured in the specialist’s versioned review gates: test in isolation, inspect renders, and require visual acceptance before production wiring.

### Evidence

- Commit: `c658fb4`
- Files: [asset-integration agent](.claude/agents/skeleton-asset-integrator.md), [preserved source image](assets/player/mannequin.png)

### Takeaway

Technical correctness and product acceptance are separate gates; screenshots and user review can invalidate an implementation that passes structural checks.

## 2026-07-22 — Closing the gap between a concept image and runtime output

### Context

After several unsatisfactory character attempts, I asked Codex for a prototype that was readable across idle, movement, combat, archery, dodge, and bullet-time poses while remaining replaceable by final art.

### How I used Codex and image generation

Codex generated three reference directions, built a native rig, separated posing from rendering behind `CharacterVisual`, and added an eight-state animation lab. It also created a standalone PNG renderer so visual iterations could happen without launching Godot.

### My review and decision

I selected a simplified concept, then rejected the first runtime translation because it did not resemble the generated image. Codex acknowledged concrete mismatches in outline weight, proportions, head, limbs, and feet and revised both the renderer and rig. The committed state remained a procedural approximation; I subsequently asked to use real separated image parts instead of continuing to redraw the concept as capsules.

### Verification

The lab and main scene were run with Godot 4.7, and render previews were committed for comparison. Those checks established that the code ran and all poses rendered; my visual comparison established that runtime fidelity was still an unresolved requirement.

### Evidence

- Commits: `a24d638`, `7bb74a0`, `764a329`
- Files: [visual façade](scripts/player/character_visual.gd), [pose controller](scripts/player/prototype_character_rig.gd), [procedural renderer](scripts/player/prototype_character_renderer.gd), [animation lab](scenes/dev/character_animation_lab.tscn), [offline renderer](tools/render_prototype_character.py), [concept notes](assets/concepts/prototype_character/README.md)

### Takeaway

An executable, reusable architecture does not guarantee fidelity to a visual reference; the acceptance loop must compare the actual runtime output with the chosen concept.

## 2026-07-29 — Turning agent output into a gated asset pipeline

### Context

After rejecting a procedural approximation, I needed a repeatable path from editable art to the game. The first committed toolchain used Blender, adding an import bridge that conflicted with the chosen native 2D architecture.

### How I used Codex

I used a specialized asset-production agent with explicit boundaries: review the Inkscape source, review a fast vector preview, compare it in an isolated Godot lab, then hand approved work to the production integrator.

### AI proposal

The pipeline kept SVG and JSON keyframes as reviewable sources, generated previews outside the engine, reused those keyframes for fidelity checks, and converted approved clips to Godot’s native animation format.

### My review and decision

I did not retain the Blender route. I adopted the 2D workflow and encoded three human approval gates in both the workflow document and the agent’s instructions. I kept the JSON reader confined to the lab; production uses `AnimationPlayer`, avoiding a development convenience becoming a runtime dependency.

### Verification

The repository retains vector and Godot-rendered GIFs for comparison. The later jump and run integrations reuse the workflow, while validation scripts check native playback, slow motion, landing recovery, and preservation of animation speed.

### Evidence

- Commits: [`0c56b4e`](https://github.com/shinlabs/btgame/commit/0c56b4e4d43649cdab538737c08b7a72af793649), [`94323bc`](https://github.com/shinlabs/btgame/commit/94323bc6629e4074065522b9e268cab8aa1dfc13), [`b21221c`](https://github.com/shinlabs/btgame/commit/b21221ca633a37f787bdd2e3df98cfcd8f3c8858), [`da2218e`](https://github.com/shinlabs/btgame/commit/da2218e18377958c62e01a12c68ff70eef0e6e1a)
- Files: [animation workflow](ANIMATION_WORKFLOW.md), [asset-production agent](.codex/agents/btgame_asset_producer.toml), [pipeline validation notes](scripts/pipeline/pipeline_smoke_test.md)

### Takeaway

Agent specialization becomes safer when each phase has a narrow artifact, a verifiable boundary, and an explicit human decision before downstream integration.

<!-- journal-ai:last-analyzed-commit: da2218e18377958c62e01a12c68ff70eef0e6e1a -->
<!-- More entries to come -->
