# Review standards

Every finding needs a concrete case: "this input or situation leads to this problem". No case, no finding. No style taste, no vague worries.

## Order of importance

1. **Correctness**: wrong result, crash, missed edge case (empty, zero, last item, rounding, time zones), callers that disagree with what a function returns, the same rule applied differently in two places.
2. **Safety**: injection, weak randomness, secrets in code, missing checks on input from users; data loss (swallowed errors, wrong write order, missing transaction).
3. **Scale and concurrency**: check-then-write races, work repeated by every process, unbounded growth, per-process state that must be shared.
4. **Missing tests**: risky logic (branch, parser, money, security, data writes) without a test that fails when it breaks.
5. **Speed**: real slowdowns only; call out repeated work in hot paths as suggestions.
6. **Lean**: dead code, unused options/flags/config, speculative features, duplicate helpers, wrappers that only pass calls through, functions doing several jobs.

## Rules

- Read the connected code, not only the diff.
- A `shortcut:` comment that names its limit is a decision, not a finding, unless the expected load already crosses it.
- Propose the smallest fix that works. Prefer fixes that delete code. Never add layers, frameworks, or config the problem does not need.
- Rank findings by severity. Group them as **Must fix**, **Should fix**, **Nice to have**; skip empty groups; keep at most 20 findings and say how many smaller ones were left out.
- For each finding give: location, what it is, the concrete failure case, the fix, and what happens if skipped.
- End with a one-line verdict and a `Not checked:` list for parts not read or not run.
- This is a report unless the user asks for fixes; do not edit files during a review.
