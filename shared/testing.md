# Testing rules

Shared reference for writing tests and the red → green loop. Used by `implement` (test-first mode) and `diagnose` (regression tests). Every section applies on every cycle: consult before and during the loop, not after. When exploring the codebase, read `GLOSSARY.md` if it exists so test names and interface vocabulary match the project's domain language, and respect ADRs in the area.

## What a good test is

Tests verify behavior through public interfaces, not implementation details. Code can change entirely; tests should not. A good test reads like a specification ("user can checkout with valid cart") and survives refactors because it does not care about internal structure.

- **Integration-style**: test through real interfaces, not mocks of internal parts.
- Assert observable outcomes users/callers care about; one logical assertion per test.
- Describe WHAT, not HOW.

## Seams: where tests go

A **seam** is the public boundary where you observe behavior without reaching inside. Tests live at seams, never against internals.

Before writing tests, write down the seams under test and confirm them with the user. Give each proposed seam one line on what it catches and what it misses. You cannot test everything; agreeing seams up front puts effort on critical paths and complex logic.

When the interface shape itself is in question (module depth, where the seam belongs, what to expose), use the terms in `references/shared/deep-module-vocab.md`.

## Anti-patterns

- **Implementation-coupled**: mocks internal collaborators, tests private methods, asserts call counts/order, or verifies through a side channel (querying the DB instead of the interface). Tell: the test breaks when you refactor while behavior is unchanged.
- **Tautological**: the expected value recomputes the answer the way the code does (`expect(add(a,b)).toBe(a+b)`). Use an independent source of truth: a known-good literal, a worked example, the spec.
- **Mock drift**: a boundary mock returns, raises, or writes something the real dependency never would. Take mock behavior from an independent source too: recorded response, docs/types, contract test.
- **Horizontal slicing**: writing all tests first, then all implementation. Tests then verify imagined behavior and become insensitive to real changes. Work in **vertical slices**: one test → one implementation → repeat, each test a tracer bullet shaped by what the last cycle taught you.

## Mocking

Mock at **system boundaries** only:

- External APIs (payment, email, ...)
- Databases (sometimes — a real test DB is usually better)
- Time and randomness
- Filesystem (sometimes)

Do not mock your own modules, classes, or internal collaborators.

Design boundaries for mockability:

1. **Accept dependencies, don't create them** — pass external clients in; do not instantiate them inside the function.
2. **Prefer SDK-style interfaces** — one specific function per external operation instead of a generic fetch with conditional logic.
3. **Return results, don't produce side effects** where practical; small surface area means fewer tests and simpler setup.

## Rules of the loop

- **Red before green.** Write one failing test first, run it, and see it fail for the right reason. If it passes, it is not testing the new behavior.
- **Green:** write only enough code to pass that test. Do not anticipate future tests or add speculative features.
- **One slice at a time.** One seam, one test, one minimal implementation per cycle.
- **Refactoring is not part of the loop.** It belongs to the review stage; clean up structure after the behavior is green and covered.
- Do not weaken assertions to make a test pass; fix the code or challenge the requirement.
- Cover edge cases (empty, zero, boundary, error) where the behavior matters.
