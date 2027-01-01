# Building the feedback loop

## Ways to construct one, roughly in order

1. **Failing test** at whatever seam reaches the bug: unit, integration, e2e.
2. **HTTP request script** against a running dev server.
3. **CLI invocation** with a fixture input, diffing stdout against a known-good snapshot.
4. **Headless browser script** using browser automation already available in the project or environment, asserting on DOM, console, or network.
5. **Replay a captured trace**: save a real request, payload, or event log to disk and replay it through the code path in isolation.
6. **Throwaway harness**: spin up a minimal subset of the system (one service, mocked dependencies) that exercises the bug path in a single call.
7. **Property / fuzz loop**: if the bug is "sometimes wrong output", run many random inputs and look for the failure mode.
8. **Bisection harness**: if the bug appeared between two known states (snapshot, dataset, version), automate "load state X, check, repeat" across the known range until the first failing state is isolated.
9. **Differential loop**: run the same input through old vs new version (or two configs) and diff outputs.
10. **Human-in-the-loop sequence**: last resort. If a human must click or approve, drive them with explicit ordered instructions (open this, do that, paste the result) so the loop stays structured. Never sign in or handle credentials for them.

## Tighten the loop

Treat the loop as a product. Once you have one, ask:

- **Faster?** Cache setup, skip unrelated initialization, narrow the scope.
- **Sharper signal?** Assert the specific symptom, not "didn't crash".
- **More deterministic?** Pin time, seed RNG, isolate the filesystem, freeze the network.

A 30-second flaky loop is barely better than none; a 2-second deterministic loop is a debugging superpower.

## Non-deterministic bugs

The goal is not a clean repro but a **higher reproduction rate**. Loop the trigger 100 times, parallelize, add stress, narrow timing windows, inject sleeps. A 50% flake is debuggable; 1% is not — keep raising the rate until it is debuggable.

## Completion checklist for Phase 1

- [ ] Red-capable: drives the real bug path and asserts the user's exact symptom.
- [ ] Deterministic (or pinned high reproduction rate for flaky bugs).
- [ ] Fast: seconds, not minutes.
- [ ] Agent-runnable; human only via an explicit HITL sequence.
- [ ] Already run at least once, with invocation and redacted output shown.
