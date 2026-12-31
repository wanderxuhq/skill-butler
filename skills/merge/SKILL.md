---
name: merge
description: "Adopt an external or newly found skill into this suite without duplicating it. Use when the user wants to merge, absorb, or import an external skill: inspect the source, decide duplicate vs existing-skill mode vs new skill vs reference-only, then update skills/shared/vendor/tests and run the suite's checks."
version: 1.0.0
status: stable
invocation: model
triggers: [merge skill, skill merge, adopt skill, import skill, external skill, external skills, merge a skill, merge external skill, 合并 skill, 合并外部 skill, 外部 skill, 外部skill, 合并进来, 吸收 skill, 导入 skill, 整合 skill, 引入 skill]
---

# merge

Goal: keep the suite small and non-overlapping. Do not add a new skill next to the existing set until you have shown it cannot merge into one of them.

Run this from the `skill-butler` repository root (the directory containing `skills/`, `shared/`, `scripts/validate-skills.mjs`). If you are elsewhere, locate that directory first (if the installed `merge` skill is a symlink into `dist/`, `readlink -f <skill path>` leads back to the repo), or ask the user. Read `skills/` and `shared/` directly; do not rely on memory of the catalog.

## 1. Read the upstream source

Read the whole upstream skill before deciding anything: its `SKILL.md`, every referenced file, and any scripts. Note:

- the deliverable it produces and when the user would invoke it;
- its trigger phrases and any upstream name users may already know;
- scripts or dependencies it requires;
- rules that overlap with the existing suite.

If the source is a URL or installed skill, locate the skill directory (commonly `~/.agents/skills/<name>/` or the repo path the user gives) and read it there.

## 2. Decide (first match wins)

Pick exactly one outcome and state it in one line:

1. **Duplicate** — same deliverable and triggers as an existing skill. Do not add a skill. Port only concrete rules, examples, or edge cases that the existing skill is missing into that skill's `references/` or into `shared/`.
2. **Fits an existing skill** (the common case) — add or extend a **mode** in that skill's `SKILL.md` (`modes`) and put details in its `references/`; or add a narrow shared rule. Keep the new mode's triggers disjoint from other skills.
3. **New capability** — no existing skill produces this deliverable. Create `skills/<kebab-name>/SKILL.md`. Show one line why it cannot be a mode of an existing skill. Add it to `CATALOG_ORDER` in `scripts/build.mjs` only if order matters.
4. **Reference only** — useful but not worth a skill/mode. Keep it under `vendor/` only; do not add it to `skills/` or the catalog.

Prefer outcome 1 or 2. If two outcomes remain plausible, choose the one that adds fewer files and fewer trigger phrases.

## 3. Write the change

- Keep `SKILL.md` short: what it does, when to use it, modes, completion. Move long examples, checklists, and templates to `references/`.
- Use `shared/` for rules needed by more than one skill and reference the concrete file (for example `references/shared/coding-principles.md`); build copies it into each skill that references it.
- Write `description` as truly distinct trigger branches; never reuse synonyms owned by another skill.
- If users know the upstream name, add it to `aliases` so the catalog and `skill-butler` can still resolve it.
- Rewrite upstream prose in the suite's concise style; do not paste essays or duplicate whole upstream files into `skills/`.
- Snapshot the upstream files under `vendor/<project>/<upstream-name>/` (or keep them if already there) and add rows to `vendor/manifest.tsv` with the upstream repo and target skill.
- Do not add runtime JS/Python unless the skill genuinely cannot work as prompt instructions. If a script is required, put it under `skills/<name>/scripts/`, keep it stdlib-only, and test it.

## 4. Update tests and verify

1. Add 2–3 rows to `tests/routes.tsv` covering the new name, triggers, and aliases (both Chinese and English where relevant).
2. Run from the repo root:

   ```bash
   node scripts/validate-skills.mjs
   node scripts/build.mjs
   node --test tests/*.test.mjs
   ```

   Fix trigger/alias collisions in the source instead of weakening or removing tests. If a test expectation genuinely changes by design, update the row in the same change.
3. If the change changes behavior (new mode, merged skill, new alias), update the README skill table and add a `CHANGELOG.md` entry when present.

## 5. Report

Reply in the user's language with:

- the decision (duplicate / existing-skill mode / new skill / reference only) and why;
- files changed (skill, shared, vendor, tests);
- validation/test result;
- anything deliberately not merged and why.

## Don't

- Don't install the upstream skill alongside this suite or add it to the catalog as a second overlapping skill.
- Don't add generic single-word triggers (for example `merge`, `review`, `fix`) that steal prompts from other skills.
- Don't hand-edit generated files (`dist/`, `dist/skills/skill-butler/references/catalog.md`).
- Don't skip the route tests or leave aliases without a test row.
