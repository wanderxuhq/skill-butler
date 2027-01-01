---
name: diagnose
description: "Diagnose a hard bug, crash, failing test, or performance regression with an evidence-first loop: build a tight feedback loop, reproduce and minimize, rank falsifiable hypotheses, instrument, fix with a regression test, clean up."
version: 1.0.0
status: stable
invocation: model
triggers: [diagnose, debug, debugging, bug, crash, failing, error, troubleshoot, fix bug, fix defect, 调试, 报错, 崩溃, 故障, 排查, 修 bug, 修复缺陷]
---

# diagnose

Find the root cause before changing code. Do not guess-fix. Skip phases only when explicitly justified. When exploring, read the project's `GLOSSARY.md` and relevant ADRs if they exist.

## Redact first

You will show commands, output, and captured artifacts. Replace every secret with `<REDACTED>`. Build loops against environment variables so credentials stay in the environment. Quote only the lines carrying signal. If redacted output is not enough, say so and ask.

## Phase 1: Build a tight feedback loop

This is the skill; everything else is mechanical. A tight pass/fail signal that goes red on this bug will lead you to the cause. Spend disproportionate effort here; be aggressive and creative, and refuse to give up. Ways to build one (failing test at a seam, HTTP script, CLI fixture diff, headless browser, replay trace, throwaway harness, property/fuzz loop, bisect harness, differential loop, HITL sequence) and how to tighten it are in `references/feedback-loop.md`.

Phase 1 is done only when you can name **one command** you have already run once (show invocation and redacted output) that is:

- **Red-capable**: drives the real bug path and asserts the user's exact symptom — not merely "doesn't crash";
- **Deterministic**: same verdict every run (for flaky bugs, a pinned high reproduction rate);
- **Fast**: seconds, not minutes;
- **Agent-runnable**: unattended; a human only through a structured HITL sequence.

If you catch yourself reading code to form a theory before this command exists, stop: that is the failure this skill prevents. If you genuinely cannot build a loop, stop and say what you tried; ask for access to the reproducing environment, a redacted artifact (log dump, HAR, core dump, recording), or permission for temporary instrumentation. Do not move to Phase 2 without a red-capable command.

## Phase 2: Reproduce and minimize

Run the loop and watch it go red. Confirm it is the failure the **user** described (not a nearby one), reproducible, and capture the exact symptom. Then shrink the repro to the smallest scenario that still goes red: cut inputs, callers, config, data, and steps one at a time, re-running after each cut. Done when every remaining element is load-bearing. Do not continue until both done.

## Phase 3: Hypothesize

Generate **3–5 ranked, falsifiable hypotheses** before testing any. State each prediction: "If X is the cause, changing Y makes the bug disappear / changing Z makes it worse." If you cannot state the prediction, discard or sharpen it. Show the ranked list to the user before testing (they may re-rank instantly); if they are AFK, proceed with your ranking.

## Phase 4: Instrument

Each probe maps to a specific prediction. Change one variable at a time. Prefer a debugger/REPL when the environment provides one; otherwise use targeted logs at distinguishing boundaries rather than "log everything". Tag debug logs with a unique prefix such as `[DEBUG-a4f2]` so cleanup is one grep. For performance regressions, logs are usually wrong: establish a baseline (timing harness, profiler, query plan), then bisect.

## Phase 5: Fix with a regression test

Write the regression test **before** the fix, but only at a **correct seam** — one that exercises the real bug pattern as it occurs at the call site. A shallow seam gives false confidence. If no correct seam exists, say so: that is itself an architecture finding. Use `implement` (test-first mode) and the seams in `references/shared/testing.md`. Turn the minimized repro into a failing test, watch it fail for the right reason — if you forced the red by mutating code or a fixture, diff against a pristine copy to prove the mutation landed before trusting it — apply the smallest fix, watch it pass, then rerun the original Phase 1 loop.

## Phase 6: Cleanup

Before declaring done:

- [ ] Original repro no longer reproduces (rerun the Phase 1 loop)
- [ ] Regression test passes, or the absent seam is documented
- [ ] All `[DEBUG-...]` instrumentation removed (grep the prefix)
- [ ] Throwaway prototypes deleted or moved to a clearly marked debug location
- [ ] The root cause is stated in the report (and in the change summary if one is written)

## Completion

Report: root cause, the failing case, the fix, tests run, the hypotheses ruled out, and what remains unverified. Follow `references/shared/coding-principles.md` for the fix itself.
