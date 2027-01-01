---
name: implement
description: "Implement a task, a ticket, or a whole spec in code with test-first verification. Modes: task (default), spec (task graph and tickets), test-first (red-green TDD loop), refactor (behavior-preserving restructuring)."
version: 1.0.0
status: stable
invocation: model
triggers: [implement, implementation, build feature, code this, write code, feature development, modify code, coding, tdd, test first, red-green-refactor, test-driven development, write tests first, unit tests, integration tests, refactor, refactoring, restructure code, 实现, 写代码, 开发功能, 改代码, 编码, 测试驱动, 先写测试, 单元测试, 集成测试, 重构, 代码重构]
modes: [task, spec, test-first, refactor]
---

# implement

Implement the requested work. Follow `references/shared/coding-principles.md`; the testing rules and red-green loop live in `references/shared/testing.md`; the behavior-preserving refactor workflow lives in `references/refactor.md`. Reply in the user's language.

## Modes

- **task** (default): implement one described task or ticket. If the user passes a ticket/spec reference, fetch it and state its title before starting; if the reference is ambiguous, ask. Inspect the relevant code, ask only blocking questions. Before changing behaviour, work test-first (below). Run typechecking and focused tests regularly, and the full suite once at the end. Review all changes made in this session before finishing (`review` senior or change mode).
- **spec**: read the spec and its tickets as a task graph and implement the whole spec in the shared workspace. Work the **frontier**: ready tickets whose blockers are done, in dependency order. When subagents are available, delegate hands-on work (including debugging) to fresh implementer subagents; when isolated copies or workspaces are available, give each its own so they do not overwrite each other, otherwise work sequentially. Keep communication sparse via context pointers to the spec, tickets, research notes saved outside the project, and changed files. Each implementer works test-first and reports changed files and checks; verify and integrate completed work (with a merger subagent when available) before starting newly unblocked tickets. At the end run `review` (change mode) on all accumulated changes and fix real findings in one fresh implementer subagent when available, otherwise directly. Update the tickets the way the project's tracker does, or report which tickets are complete when using local files. Clean up temporary workspaces. Do not silently change the spec; report mismatches or update it only when asked.
- **test-first**: run the red → green loop from `references/shared/testing.md`. Confirm the public seams under test with the user before writing tests. Red: write one small failing test, run it, watch it fail for the right reason. Green: write the minimum code that passes it. One vertical slice at a time; refactoring belongs to the review stage, not this loop. Do not weaken assertions to make a test pass.
- **refactor**: restructure code without changing behavior. Follow `references/refactor.md`: lock current behavior with characterization tests at the seams in `references/shared/testing.md`, take small steps with focused tests green after each, and use expand–contract batches for wide changes. Stop and reroute if behavior must change; finish with the full suite and `review` (change mode).

## Completion

- The requested behaviour is implemented with the smallest reasonable diff.
- Relevant tests and checks have run, or the blocker is stated clearly.
- Report: what changed, what was verified, what was skipped or not checked, and any risk.
