# Iteration scene templates

These scenes are starting points to copy, never working areas to edit directly.

## Fixed arena

`fixed_arena.tscn` provides a minimal playable test bed:

- 1280 × 720 reference viewport;
- fixed camera with no scrolling;
- flat floor spanning the full width;
- physical walls on the left and right;
- production player with keyboard and controller input;
- an `AgentWorkspace` node reserved for the conversation's prototype.

At the beginning of an iteration, copy the scene into a feature-specific
directory:

```powershell
New-Item -ItemType Directory -Force scenes/dev/iterations/<slug>
Copy-Item scenes/dev/templates/fixed_arena.tscn scenes/dev/iterations/<slug>/<slug>.tscn
```

The agent may add nodes under `AgentWorkspace`. Any temporary scripts, scenes,
or resources should remain in `scenes/dev/iterations/<slug>/`. Changes intended
for production should only be moved into shared directories after the
prototype has been approved.

To run only the copied scene:

```powershell
godot --path . res://scenes/dev/iterations/<slug>/<slug>.tscn
```

In the Godot editor, open the scene and use **F6 — Run Current Scene**, not F5,
which runs `scenes/main.tscn`.

## Isolation between conversations

A separate scene does not provide compilation isolation by itself. Two
conversations working in the same checkout immediately see each other's
unfinished files. An error can block another scene when it affects a shared
dependency, an autoload, a global class, project settings, or a script loaded
by both scenes.

The rule for genuinely parallel work is **one Codex worktree per
conversation**. In Codex Desktop, create a new conversation, select `Worktree`
below the composer, choose the integration branch as the starting point, and
then submit the task. Codex automatically creates and attaches a dedicated
worktree to that conversation.

If the conversation has already started in the local checkout, use
**Hand off → Worktree** in its header. Specialist agents invoked as subagents
deliberately remain in their parent conversation's worktree.

The conversation's **Open** button opens its directory in local tools. That
directory can be added to the Godot project manager as an independent project.
One conversation may then leave a parsing error in its worktree without
preventing another conversation's scene from running.

For a permanent Git worktree created without Codex Desktop, the manual
equivalent remains:

```powershell
git worktree add ..\btgame-<slug> -b codex/<slug>
```

Even with worktrees, two prototypes may produce Git conflicts when they modify
the same shared file. Keeping work inside the iteration directory reduces this
risk; final integration must remain an explicit, sequential step.

## Future templates

Add future test beds next to this scene, with one purpose per template, such as
`jump_arena.tscn`, `enemy_arena.tscn`, or `projectile_arena.tscn`. Keep
templates small and free of feature-specific logic.
