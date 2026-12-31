---
name: docs
description: "Write, restructure, or verify documentation for people and agents — READMEs, guides, reference docs, docs sites, AGENTS.md/CLAUDE.md, and skills. Use when asked to write, update, reorganize, or audit documentation."
version: 1.0.0
status: stable
invocation: model
triggers: [docs, documentation, readme, write docs, update docs, write documentation, write readme, docs site, agents.md, claude.md, 写文档, 更新文档, 整理文档, 文档, 文档站, 写 readme, 写readme, skill 文档]
aliases: [writing-for-agents, perfect-docs]
---

# docs

Write documentation that stays true as the code changes. One skill covers both readers; there are no modes:

- **People** (README, docs site, guides, reference): read `references/project-docs.md`.
- **Agents** (`AGENTS.md` / `CLAUDE.md`, skills, docs reached by a pointer): read `references/agent-docs.md`.

## Workflow

1. **Inspect the source of truth.** Read the code, exports, commands, config, and existing docs. Use the repo's `GLOSSARY.md` terms and casing exactly. List what the document must cover and who reads it (people learning/using vs. agents executing). Never document behavior you have not checked in source or by running the command.
2. **Give every fact one home.** It lives in exactly one place; every other page links to it, with at most a one-line gloss. Prefer pointing to the environment (`package.json` scripts, config, `--help`, directory layout) instead of restating lookups that go stale; cache only what the reader cannot look up (unwritten conventions, reasons, gotchas).
3. **Write or restructure** using the matching reference:
   - **Project/library docs**: a quick start per mode first, Learn concepts in learning-graph order, Guides for one task titled as a developer searches, Reference with one hand-written entry per public export; concise examples checked against source.
   - **Agent docs**: context pointers carry the trigger branches; keep always-loaded material short; steps carry checkable completion criteria; push branch-specific reference behind pointers; prefer positive instructions and leading words; prune duplicates, stale sediment, and no-ops.

## Verify before finishing

- Code examples compile/typecheck or are included from tested source when the project has tooling; run the commands and outputs you show.
- Every public export has a Reference entry and every entry names a public export (coverage both ways).
- Internal links and anchors resolve; moved pages/anchors have redirects or aliases.
- Re-read every changed page for duplicated facts, hedging, missing branches, or claims the source does not support.
- Report gaps, unverified areas, and checks that require project tooling you could not run.

Edit documentation only; do not rewrite unrelated pages or change product code. Summarize what changed, what was verified, and what was not checked.
