# Review standards

Every finding needs a concrete case: "this input or situation leads to this problem". No case, no finding. No style taste, no vague worries, no "consider".

## Order of importance

1. **Correctness**: wrong result, crash, missed edge case (empty, zero, last item, rounding, time zones), callers that disagree with what a function returns, the same rule applied differently in two places. At every limit, try values just below and just above it, and check each result against the rule the code itself follows, not only against the ticket's examples.
2. **Safety**: injection, weak randomness, secrets in code, missing checks on input from users; data loss (swallowed errors, wrong write order, missing transaction).
3. **Scale and concurrency**: check-then-write races, work repeated by every process, unbounded growth, per-process state that must be shared, a query per item, O(n^2) on big input. Judge against the project's expected load and say which load you assumed.
4. **Missing tests**: risky new logic (a branch, parser, money, security, data writes, a bug fix) without a test that fails when it breaks. One good test, not coverage.
5. **Speed**: real slowdowns only; call out repeated work in hot paths as suggestions.
6. **Lean**: dead code, unused options/flags/config, speculative features, duplicate helpers, wrappers that only pass calls through, functions doing several jobs. Prefer deleting code over adding layers.

## Rules

- Read the connected code, not only the diff: callers of changed functions, functions they call, tests, README, deploy config.
- Every finding needs a concrete case; re-read the lines to confirm the caller exists, the value can really be empty. Before calling code unused, grep the whole tree for it, including tests, fixtures, config, and string or dynamic references.
- Write in plain language: short sentences, explain a technical term the first time it appears.
- A `shortcut:` comment that names its limit is a decision, not a finding, unless the expected load already crosses it.
- Propose the smallest fix that works. Prefer fixes that delete code. Never add layers, frameworks, or config the problem does not need.
- For a single-axis review, group findings as **Must fix**, **Should fix**, **Nice to have** (skip empty groups), number them continuously, at most 20 findings, and say how many smaller ones were left out. For each: location, what it is, concrete failure case, the fix, and what happens if skipped.
- The two-axis change review reports **Standards** and **Spec** separately instead (see `review` modes.md); never rerank across those axes.
- End with a one-line verdict and a `Not checked:` list for parts not read or not run.
- This is a report unless the user asks for fixes; do not edit files during a review.
