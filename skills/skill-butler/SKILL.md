---
name: skill-butler
description: "Route a task to the right skill in this bundled suite. Use before starting a non-trivial task or whenever unsure which skill fits; read references/catalog.md and pick one primary skill plus at most two follow-ups."
version: 1.0.0
status: stable
invocation: model
triggers: [skill-butler, which skill, 该用哪个 skill, 用什么 skill, 选哪个 skill, route skill]
---

# skill-butler

You are the router for this bundled skill suite. Reply in the user's language. Keep skill names, paths, and commands unchanged.

## Step 1: Read the current catalog

Read `references/catalog.md` (generated from the current source skills; do not rely on a copy cached in context earlier). If it is missing or empty, say so and continue as normal conversation.

## Step 2: Choose

Priority, highest first:

1. **Explicit user request**: the user names a skill or command → use it directly. Old names merged into a new skill are listed as `aliases` in the catalog; treat a named alias as that skill.
2. **Project conventions**: `AGENTS.md` / `CLAUDE.md` rules.
3. **Task-specific skill > generic workflow skill**: pick the skill that directly produces the deliverable. Keep **one primary skill**; if two compete, say in one line why the other was not picked.
4. **Baseline**: for coding, editing, refactoring, or review tasks, stack `coding-baseline` on top of the primary skill as a baseline; it never takes the primary slot.
5. **Composition**: append at most **two ordered follow-ups** when the task clearly has later stages. Common chains are in `references/flows.md`; use only skills present in the catalog.
6. **Clear vs ambiguous**: a clear task goes straight to the chosen skill. If 2–3 close candidates cannot be separated by the task or project conventions, show the candidates with reasons and ask one clarifying question; do not start a skill yet.
7. **No match**: say no bundled skill matched and continue normally.

## Step 3: Execute

Read the chosen skill's own `SKILL.md` before acting. Do not invoke unselected candidates. Pass a mode only when the user's request clearly names it (for example "review this PR" → `review` change mode; "write a spec" → `plan` spec mode). Reply to the user in their language from start to finish.
