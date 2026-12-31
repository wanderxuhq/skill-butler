# Review modes

## change

1. Determine the fixed point (explicit commit, branch base, or merge-base); review the diff since then.
2. **Standards axis**: check against repo conventions, linters, documented style, and the shared review standards.
3. **Spec axis**: check against the originating issue/spec; flag missing or extra scope.
4. Report the two axes side by side; if subagents are available, the axes can run in parallel. Do not edit.

## senior

Review as the senior developer who gets paged when it breaks. Cover correctness, safety, load/concurrency, missing tests on risky paths, slow paths, and unnecessary code. Each finding explains the failure in plain language.

## repo

Whole-repo audit. Prioritize bug/security/data-loss risks, then risky untested code, then speed, then lean findings. Rank findings; do not rewrite code in the report.

## architecture

Look for deepening opportunities using `references/shared/deep-module-vocab.md` and `references/shared/domain-modeling.md`:
- pass-through wrappers and shallow modules
- leaky interfaces or rules repeated in several callers
- hard-to-test seams
- domain concepts scattered or misnamed

Output candidates ordered by leverage. For the chosen candidate, produce a short plan; do not refactor in the review step.
