---
name: diagnose
description: "Diagnose a bug, crash, failing test, or performance regression with an evidence-first loop: reproduce, minimize, hypothesize, instrument, fix with a regression test."
version: 1.0.0
status: stable
invocation: model
triggers: [diagnose, debug, bug, crash, failing, error, 调试, 报错, 崩溃, 故障, 排查, 修 bug, 修复缺陷]
aliases: [diagnosing-bugs]
---

# diagnose

Find the root cause before changing code. Do not guess-fix.

## Loop

1. **Reproduce**: build a deterministic failing case; run it and capture the actual output. If it cannot be reproduced, say what is missing and what information is needed.
2. **Minimize**: reduce the case, inputs, and environment until only the bug remains.
3. **Hypothesize**: list plausible causes and choose the one most likely to explain the evidence; say what observation would disprove it.
4. **Instrument**: inspect the relevant code, logs, metrics, or traces; compare with a working case.
5. **Fix**: when the cause is clear, fix it with the smallest change and use `tdd` to add a failing regression test first.
6. **Verify**: rerun the original reproduction and the relevant test suite.

## Rules

- Follow `references/shared/coding-principles.md`; keep the fix surgical.
- Treat error messages as evidence, not as a thing to suppress.
- Do not add retries/timeouts/fallbacks just to hide a failure you have not explained.
- If the bug is a performance regression, measure before and after; name the hot path.

## Completion

Report: root cause, the failing case, the fix, tests run, and what remains unverified.
