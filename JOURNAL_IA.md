# AI-Assisted Development — Learning Journal

A personal log of my hands-on learning with Claude Code, using a side project (a Godot game) as a sandbox.

My background: Node.js / TypeScript engineer. This journal focuses on **how I learned to work with AI tooling**, not on the game itself.

---

## Getting started — defining a project with AI

Used Claude Code to articulate and structure a project vision from scratch. Learned that the quality of the output depends heavily on how clearly you express intent upfront.

**Key takeaway:** AI is a good thinking partner for scoping — it pushes you to be precise about what you actually want.

---

## Iterative code generation

Used Claude Code to generate code step by step, one small feature at a time rather than asking for a full system at once.

**Key takeaway:** Small, focused prompts produce better results than large, open-ended ones. The iterative loop (generate → review → adjust) feels close to pair programming.

---

## Debugging and fixing with AI

Used Claude Code to diagnose and fix bugs (positioning, camera behavior). The model can read context, spot the issue, and propose a targeted fix.

**Key takeaway:** AI-assisted debugging is effective when you give it the right context. Learned to include error messages, relevant code snippets, and the expected behavior in my prompts.

---

## Refactoring and architecture

Used Claude Code to refactor code toward better separation of concerns — splitting responsibilities across files and modules.

**Key takeaway:** AI can suggest structural improvements, but you still need to understand the codebase to validate them. It doesn't replace architectural judgment, it accelerates it.

---

## Combining multiple AI tools

Used Claude Code for code alongside a dedicated image generation tool (Ludo AI) for assets. Had to adapt the architecture to integrate externally generated content.

**Key takeaway:** Real-world AI workflows often combine specialized tools. The integration work — making different AI outputs fit together — is still a developer responsibility.

---

## Using AI to choose the right AI model

Set up a ComfyUI pipeline to generate visual assets locally. A first model gave unsatisfying results. Instead of trying models at random, I described the problems to Claude — what looked wrong, what I wanted to avoid — and let it recommend a better-suited model from Hugging Face.

**Key takeaway:** AI can help you navigate the AI tooling landscape itself. Describing failure modes is often more effective than describing desired outcomes. It turns model selection from trial-and-error into a more informed decision.

---

## Building custom AI sub-agents

Created two specialized Claude Code sub-agents for recurring tasks — one to draft journal entries, another to review code architecture. Rather than wiring them to trigger automatically on codebase changes, I'm invoking them manually for now, to observe how they behave before deciding whether to automate them.

**Key takeaway:** When introducing autonomous AI agents into a workflow, running them on-demand first builds trust and surfaces edge cases before handing over the trigger.

---

## Scoping AI permissions with hooks

Wired up a hook that temporarily grants full tool permissions for a single prompt, then automatically revokes them once the agent finishes processing. This lets me unblock trusted, low-risk tasks without leaving broad access open by default — and I deliberately keep this off for sensitive operations like production deployments.

**Key takeaway:** Elevated AI permissions should be scoped and time-boxed, not a standing setting, with sensitive operations explicitly excluded.

---

<!-- More entries to come -->
