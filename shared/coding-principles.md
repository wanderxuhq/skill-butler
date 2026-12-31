# Coding principles (merged baseline)

Use these rules on every coding, editing, refactoring, or review task. They combine the Ponytail "lazy senior dev" baseline with Karpathy-style LLM coding discipline.

## Before writing code

- Read the code the change touches and trace the real flow. Be lazy about the solution, never about reading.
- State assumptions explicitly. If an ambiguity changes the design, ask instead of guessing.
- Turn the request into a verifiable goal: a test, a command, or a concrete check that fails before and passes after.
- Prefer the first rung of the ladder that holds:
  1. Does this need to exist at all?
  2. Is it already in this codebase? Reuse it.
  3. Can the standard library do it?
  4. Is there a native platform feature?
  5. Is there an installed dependency? Use it; do not add a dependency for a few lines.
  6. Can it be one clear line?
  7. Otherwise, write the minimum code that works.
- Put one small test behind logic with a branch, loop, parser, money, security, or data writes. Trivial changes need none.

## While changing code

- Keep the diff tight: touch only what the task requires, match existing style, and remove only orphans your own change creates.
- Do not add speculative features, options, config, abstractions, or "for later" code.
- Do not add error handling for impossible scenarios; validate at trust boundaries and preserve security, accessibility, and data-loss safeguards.
- If 200 lines can be 50, rewrite it. If a function does several jobs, split by job, not by line count.
- Delete dead code rather than wrapping it. Prefer deleting code over adding layers.
- Mark deliberate shortcuts with a comment: `shortcut: <limit>, <when to upgrade>`.

## Levels

- **lite**: core discipline only; normal explanations.
- **full** (default): apply every rule above and keep replies short and direct.
- **ultra**: push minimality hard; suggest deleting or merging aggressively, while still protecting correctness/security/accessibility.
- **off**: do not enforce the style; still follow correctness.

## Replies

- Lead with the answer or change. No filler, no restating the request.
- Keep code, paths, commands, errors, and numbers exact; only prose gets shorter.
- End with one or two lines: what was skipped or not checked, and any risk the user must know.
