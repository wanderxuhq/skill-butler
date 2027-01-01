# Common chains

Reference only. Use only skills present in `catalog.md`; never fill a whole chain in one routing call.

## Multi-skill requests

- **Sequential**: later skills depend on earlier output; follow one of the chains below.
- **Parallel / co-delivery**: independent deliverables (for example code + docs) get one supporting skill each. Run them in parallel when independent, or after the lead when dependent. Give each deliverable exactly one owner.
- Budget: at most 3 task skills per routing call (lead + up to 2 supporting), plus `coding-baseline` as a baseline; if more are needed, finish the current stage and route again.
- Examples: implement a feature and update README → `implement` (lead) + `docs` (supporting); diagnose and fix a bug → `diagnose` (lead) → `implement` (test-first) → `review`; review a change and fix findings → `review` → `implement`; clarify a requirement then plan it → `clarify` → `plan`.

- **Vague request to implementation**: `clarify` (docs mode when ADR/glossary needed) → `plan` (spec or tickets) → `implement` → `review` (change mode).
- **Small bug**: `diagnose` → `implement` (test-first mode) → `review`.
- **Cross-session work**: `plan` (wayfinder) → `clarify` / `plan` per decision → `implement`.
- **Unfamiliar codebase**: `understand` (graph mode) → `understand` (ask / explain / diff) → `plan` or `review`.
- **Architecture or refactor review**: `understand` (domain/explain) → `review` (architecture mode) → `plan` (spec) → `implement`.
- **Behavior-preserving refactor**: `review` (architecture) → `plan` (tickets) → `implement` (refactor mode) → `review`.
- **Test-first feature**: `implement` (test-first mode) → `review`.
- **Ship a finished change**: `review` (change mode) → `ship`.
- **Security review**: `review` (security mode) → `implement` → `review` (change mode).
- **Write or organize docs**: `docs` (preceded by `understand` when the codebase is unfamiliar).
- **Adopt an external skill**: `merge` (propose; classify by deliverable with `clarify` interview frontier rounds; after confirmation apply and `review` change mode against the proposal).
