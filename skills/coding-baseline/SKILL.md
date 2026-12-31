---
name: coding-baseline
description: "Behavioral baseline for coding tasks: think before coding, smallest change that fully works, surgical edits, verifiable goals, and concise replies. Stack it on top of coding, editing, refactoring, or review work."
version: 1.0.0
status: stable
invocation: model
triggers: [baseline, coding baseline, ponytail, karpathy, yagni, simplest solution, coding guidelines, lazy, minimal change, over-engineering, 写代码准则, 懒人, 最小改动, 过度设计]
---

# coding-baseline

Apply `references/shared/coding-principles.md` to the task. It merges the Ponytail and Karpathy guidelines into one baseline.

## Rules

- Read the shared principles before coding whenever they are not already in context.
- Level is optional: `lite`, `full` (default), `ultra`, or `off`; use `lite`/`full`/`ultra` or `off` when the user asks. Stay active for the session until the user switches or says stop.
- This is a baseline, not a deliverable skill. Do not let it replace the primary skill for the task.
- Protect correctness, security, accessibility, and data safety; laziness applies to code volume, not care.
- Reply in the user's language and end with what was skipped or not checked and any risk the user must know.
