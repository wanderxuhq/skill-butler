# Common chains

Reference only. Use only skills present in `catalog.md`; never fill a whole chain in one routing call.

- **Vague request to implementation**: `clarify` (docs mode when ADR/glossary needed) → `plan` (spec or tickets) → `implement` → `review` (change mode).
- **Small bug**: `diagnose` → `implement` (test-first mode) → `review`.
- **Cross-session work**: `plan` (wayfinder) → `clarify` / `plan` per decision → `implement`.
- **Unfamiliar codebase**: `understand` (graph mode) → `understand` (ask / explain / diff) → `plan` or `review`.
- **Architecture or refactor review**: `understand` (domain/explain) → `review` (architecture mode) → `plan` (spec) → `implement`.
- **Test-first feature**: `implement` (test-first mode) → `review`.
- **Adopt an external skill**: `merge` (propose; classify by deliverable with `clarify` interview frontier rounds; after confirmation apply and `review` change mode against the proposal).
