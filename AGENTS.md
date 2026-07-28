# BTGame — Working Agreements

## Godot iteration conversations

These rules apply to top-level conversations implementing gameplay prototypes
or test scenes in parallel.

1. Start the conversation in a **Codex-managed worktree**. In Codex Desktop,
   select `Worktree` below the composer before sending the first message, then
   select the integration branch as the starting point.
2. At the beginning of the task, inspect the checkout with:

   ```powershell
   git rev-parse --show-toplevel
   git rev-parse --git-dir
   git rev-parse --git-common-dir
   ```

   If an explicitly parallel task started in the local checkout, do not create
   a nested worktree from the agent and do not begin editing. Tell the user to
   use **Hand off → Worktree** in the conversation header.
3. Copy the appropriate scene template to
   `scenes/dev/iterations/<slug>/<slug>.tscn`. For a fixed arena, start from
   `scenes/dev/templates/fixed_arena.tscn`.
4. Place experimental nodes under `AgentWorkspace`. Keep experiment-specific
   scripts, scenes, and resources in
   `scenes/dev/iterations/<slug>/`.
5. Run the copied scene with F6 in Godot or directly with:

   ```powershell
   godot --path . res://scenes/dev/iterations/<slug>/<slug>.tscn
   ```

6. At handoff, report the absolute worktree path, the scene path to run, and
   any shared dependencies that were modified.

Subagents declared in `.codex/agents/` never create their own worktree. They
work inside the parent conversation's worktree so their changes remain
immediately visible and verifiable by the parent.

Do not merge, commit, or push an iteration unless the user explicitly asks.
