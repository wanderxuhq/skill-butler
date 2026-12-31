---
name: implement
description: "Implement a task or a whole spec in code with tests and verification. Modes: task (single described task) and spec (work through a spec and its tickets)."
version: 1.0.0
status: stable
invocation: model
triggers: [implement, implementation, build feature, code this, 实现, 写代码, 开发功能, 改代码, 编码]
aliases: [implement-spec]
modes: [task, spec]
---

# implement

Implement the requested work. Follow `references/shared/coding-principles.md` and use `tdd` for behaviour changes. Reply in the user's language.

## Modes

- **task** (default): implement one described task. Inspect the relevant code first, ask only blocking questions, make the smallest change that fully works, add/keep tests, run the relevant checks, and review the diff before finishing.
- **spec**: read the spec and its tickets. Work ready tickets in dependency order; when independent tickets are parallelizable and subagents are available, delegate them, then integrate and verify. Do not silently change the spec; report mismatches or update it only when asked.

## Completion

- The requested behaviour is implemented with the smallest reasonable diff.
- Relevant tests and checks have run, or the blocker is stated clearly.
- Report: what changed, what was verified, what was skipped or not checked, and any risk.
- Do not commit or push unless asked.
