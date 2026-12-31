---
name: merge
description: "Maintain this skill suite when adopting an external or newly found skill without duplicating it. Use when the user wants to merge, absorb, or import an external skill: inspect it, discuss the overlap and classification with the user, and only after confirmation update skills/shared/tests and run the suite's checks."
version: 2.0.0
status: stable
invocation: model
triggers: [merge skill, skill merge, adopt skill, import skill, external skill, external skills, merge a skill, merge external skill, 合并 skill, 合并外部 skill, 外部 skill, 外部skill, 合并进来, 吸收 skill, 导入 skill, 整合 skill, 引入 skill]
modes: [propose, apply]
---

# merge

Keep the suite one coherent set. Never install an absorbed skill alongside the suite or add a second overlapping skill. Work in two modes: **propose** (default, read-only) and **apply** (only after the user confirms the proposal).

You are part of this suite, so reuse its skills instead of reinventing them: `clarify` for the classification discussion, `plan` when the change spans several skills, `implement` (test-first mode) when a script is truly needed, and `review` (change mode) on the diff before finishing. Read each used skill's `SKILL.md` when applying it. See `references/classification.md` for the comparison material and `references/proposal-template.md` for the output format.

Run from the `skill-butler` repository root (contains `skills/`, `shared/`, `scripts/validate-skills.mjs`). If you are elsewhere, locate it first — an installed `merge` symlink that points into `dist/` resolves back to the repo via `readlink -f <skill path>` — or ask the user. Read `skills/` and `shared/` directly; do not rely on memory of the catalog.

## 1. Inspect the source (read-only)

Read the whole upstream skill: `SKILL.md`, every referenced file, and any scripts. Summarize in the user's language:

- deliverable and when a user would invoke it;
- trigger phrases and the upstream name users may know;
- inputs, steps, outputs, completion criteria;
- scripts, dependencies, external services, or assets;
- anything overlapping with the suite.

Sources may be a local directory, an installed skill (commonly `~/.agents/skills/<name>/`), or a git URL. For a URL, clone or inspect it under the repository's ignored `.cache/merge/`; never run upstream scripts or install commands during intake. Do not copy snapshots into the repo: git already tracks versions of the suite.

## 2. Discuss the classification with the user

Classification is a conversation, not a silent decision. Compare the source against every skill in `skills/` and the rules in `shared/` across deliverable, trigger moment, process, completion criteria, and dependencies. Present:

- the closest existing skill(s)/mode(s)/shared rule(s) and the concrete overlap;
- the viable options from `references/classification.md` with trade-offs;
- your recommendation and why.

Use `clarify` (workflow/interview) for this discussion: ask focused questions, give a recommendation, and let the user choose. Do not treat "same responsibility" as automatic grounds for a merge; the user decides. Only call something `duplicate` or `mode` after they agree.

## 3. Propose the merge plan

Use `references/proposal-template.md`. The proposal states the agreed classification, target skill/mode, what to keep vs drop from upstream, trigger/alias changes, files to change, tests to add, and open questions. In `propose` mode, stop here. In `apply` mode, do not touch files until the user explicitly confirms the proposal (for example "按这个方案改" or "直接合并"). If the user only asks to merge without approving the classification, stop at the proposal.

## 4. Apply (after confirmation only)

- Keep `SKILL.md` short; put details in the skill's `references/`. Use `shared/` for rules used by more than one skill (reference them via concrete files such as `references/shared/coding-principles.md`).
- Write `description` as distinct trigger branches; never reuse synonyms owned by another skill or add generic single-word triggers. Register new modes in `modes`.
- Keep upstream names users know as `aliases`.
- Rewrite upstream prose into concise suite instructions; do not paste whole upstream documents.
- No vendor snapshots or provenance files: git history and the commit message are the version record. Mention the source repo/commit in the report when known.
- Scripts: default to none. If one is truly necessary, explain what it does and why prompt instructions cannot do it, and get the user's agreement first. Then add it only under `skills/<name>/scripts/` using the standard library, with a test (use `implement` test-first mode). Never execute upstream scripts while merging.
- Don't hand-edit generated files (`dist/`, `dist/skills/skill-butler/references/catalog.md`).

## 5. Verify and review

1. Add route tests to `tests/routes.tsv` for the new/changed triggers and aliases (2–3 rows, Chinese and English where relevant), plus a boundary case when overlap is subtle.
2. Run from the repo root:

   ```bash
   node scripts/validate-skills.mjs
   node scripts/build.mjs
   node --test tests/*.test.mjs
   ```

   Fix trigger/alias conflicts in the source; do not weaken or delete tests.
3. Review the diff with the suite's `review` skill (change mode) and fix real findings.
4. Update the README skill table or description when behavior changes. Do not commit or push unless the user asks.

## 6. Report

Reply in the user's language with: the agreed classification and why, files changed, which upstream parts were kept or dropped, validation/test results, and review outcome. If anything was rejected or left out, say why.
