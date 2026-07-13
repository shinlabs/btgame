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
- Character/enemy animation: rigged and animated externally in DragonBones, then exported and integrated into Godot.
- Godot-side skeletal/animation code must be built to receive an externally authored rig + animation set, not just the current placeholder stick-figure.

## Phase details

- No further detail captured yet beyond the three named phases (combat, chase, archery) and the shared bullet-time core.

## Development process

- User works iteratively: states the overall target vision first, then implements one small step at a time.
- Don't build whole systems in one pass.

## Anything else

- (none yet)
