# skill-butler flows (common ordered chains)

> Reference only, not a rigid workflow. Use only skills actually present in the current Agent catalog; skip missing steps or ask the user first.
> Every routing decision still follows: explicit user request > project AGENTS.md/CLAUDE.md conventions > custom rules.md > task-specific skill > generic workflow skill > behavior baselines.
> Always answer the user in the language they use.

- **Vague request → implementation**
  `grill-me` or `grill-with-docs` (when ADR / glossary docs are needed) → `to-spec` → `to-tickets` → `implement` (`implement-spec` for larger work) → `tdd` → `code-review` → `pr` → `retro`
  Usually take the clarification step as the primary skill and add at most 1–2 critical follow-ups; never pack the whole chain into one routing call.

- **Small bug fix**
  `diagnosing-bugs` (reproduce, locate) → `tdd` (write the failing test first) → `code-review`

- **Large multi-session work**
  `wayfinder` (turn decisions into a map / decision tickets) → `grill-me` / `to-spec` per item → `implement-spec`

- **Understand an unfamiliar codebase**
  Start with `understand` (build a knowledge graph) → `understand-chat` / `understand-explain` / `understand-diff`;
  or `graphify` (queryable graph + report, good for `graphify query` / `graphify path`).

- **Architecture / workflow / sequence / ERD diagrams**
  Understand the source first: `understand` or `graphify` for a codebase, then `archify` to draw;
  use `archify-pr` to explain structural changes in a branch / diff / PR.

- **Code review / quality checks**
  Single change review: `ponytail-review` or `code-review` (choose based on whether the focus is general quality or spec/standards compliance);
  whole-repo health check, bloat removal: `ponytail-audit`.

- **Writing docs**
  Library / docs site: `perfect-docs`; skills or AGENTS.md / CLAUDE.md for agents: `writing-for-agents`;
  long-form writing: `writing-fragments` → `writing-beats` → `writing-shape`.

- **Long-conversation handoff**
  `handoff` (local document) or `claude-handoff` (hand off to a fresh background Agent).

- **Getting external information**
  `research` (trusted primary sources captured to Markdown) or `agent-reach` (read/search web and social platforms);
  for local codebase graph queries use `graphify` / `understand`.

- **Writing a PR description**
  `pr` (combine with `code-review` findings when useful).

- **Behavior baselines**
  `ponytail` / `karpathy-guidelines` are baselines for coding tasks; stack them as principles without taking the primary skill slot.
