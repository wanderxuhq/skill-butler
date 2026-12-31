---
name: tdd
description: "Test-driven development in small red-green-refactor loops. Use for features, bug fixes, or any behaviour change where tests are wanted or the user mentions test-first, TDD, or red-green-refactor."
version: 1.0.0
status: stable
invocation: model
triggers: [tdd, test first, red-green-refactor, 测试驱动, 先写测试, 单元测试, 集成测试]
---

# tdd

Build or fix behaviour in small red-green-refactor loops.

## Loop

1. **Red**: write one small failing test that describes the next behaviour. Run it and watch it fail for the right reason. If it passes, the test is not testing the new behaviour.
2. **Green**: write the minimum code that makes that test pass. Do not add unrelated features.
3. **Refactor**: remove duplication and improve names/structure while all tests stay green.

## Rules

- Prefer a few integration tests at real seams over many mocks of internals.
- One vertical slice at a time; keep each loop small enough to understand.
- Cover edge cases (empty, zero, boundary, error) where the behaviour matters.
- Do not weaken assertions to make a test pass; fix the code or challenge the requirement.
- Follow `references/shared/coding-principles.md` when coding baseline is not already applied.

## Completion

Report the tests added, that they failed before the fix and pass after, and any remaining risk or skipped case.
