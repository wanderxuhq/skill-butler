# Refactor mode

Behavior-preserving by default. If the goal requires a behavior change, stop: implement that behavior separately (`task` or `test-first` mode), then resume the refactor.

## 1. Lock existing behavior

- Read the target and its callers. List the behavior that must not change: inputs/outputs, errors, side effects, ordering, performance contract.
- Pick seams per `references/shared/testing.md` and add characterization tests that pass on the current behavior, especially around code you will move or rename. Reuse existing tests when they already cover a seam.
- If no seam can observe the behavior, say so: that is itself an architecture finding. Do not refactor blind.

## 2. Move in small steps

- Make one mechanical change at a time; after each step, run the focused tests and keep them green.
- Follow `references/shared/coding-principles.md`: keep the diff surgical, match surrounding style, and record unrelated issues instead of fixing them mid-refactor.
- If a step turns red for a reason other than the intended mechanics, revert it and re-plan. Do not weaken assertions to make it pass.

## 3. Expand–contract for wide changes

Use this when many call sites or a public interface changes (the same sequence `plan` uses for tickets):

1. **Expand**: add the new form beside the old so nothing breaks.
2. **Migrate**: move call sites over in batches sized by blast radius; tests stay green because the old form still exists.
3. **Contract**: delete the old form once no caller remains.

If a batch cannot stay green alone, keep the batches but verify them together on a shared integration branch before contracting.

## 4. Finish

- Run the full test suite, typecheck, and lint once at the end.
- Review the diff with `review` (change or senior mode) and confirm behavior is unchanged.
- Report: what moved, checks run, behavior intentionally preserved, and follow-up findings left unfixed.
