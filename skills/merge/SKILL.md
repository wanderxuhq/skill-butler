---
name: merge
description: "Maintain this skill suite when adopting an external or newly found skill without duplicating it. Use when the user wants to merge, absorb, or import an external skill: inspect it, classify it by deliverable against the suite with the user via clarify, and only after confirmation update skills/shared/tests and run the checks."
version: 1.0.0
status: stable
invocation: model
triggers: [merge skill, skill merge, adopt skill, import skill, external skill, external skills, merge a skill, merge external skill, merge into suite, absorb skill, bring in skill, 合并 skill, 合并外部 skill, 外部 skill, 外部skill, 合并进来, 吸收 skill, 导入 skill, 整合 skill, 引入 skill]
modes: [propose, apply]
---

# merge

Keep the suite one coherent set. Never install an absorbed skill alongside the suite or add a second overlapping skill.

## Modes

- **propose** (default): read-only; inspect the source, discuss classification, and stop at the proposal.
- **apply**: after the user confirms the proposal, edit skills, shared rules, docs, and tests, then verify.

You are part of this suite, so reuse its skills instead of reinventing them: `clarify` (interview mode) for the classification discussion, `plan` to break down a merge that spans several skills, `implement` (test-first mode) when a script is truly needed, and `review` (change mode) on the changed files before finishing, using the confirmed proposal as the Spec axis. Read each used skill's `SKILL.md` when applying it. See `references/classification.md` for the comparison material and `references/proposal-template.md` for the output format.

Run from the `skill-butler` project root (contains `skills/` and `shared/`). If you are elsewhere, locate it first — an installed `merge` symlink resolves back to the project copy when you follow the symlink to its physical path — or ask the user. Read `skills/` and `shared/` directly; do not rely on memory of the catalog.

## 1. Inspect the source (read-only)

Read the whole upstream skill: `SKILL.md`, every referenced file, and any scripts. For a large upstream project, `understand` (graph/explain) can map it first, but still read the skill files in full before classifying. Summarize in the user's language:

- deliverable and when a user would invoke it;
- trigger phrases and the upstream name users may know;
- inputs, steps, outputs, completion criteria;
- scripts, dependencies, external services, or assets;
- anything overlapping with the suite.

Sources may be a local directory, an installed skill (commonly `~/.agents/skills/<name>/`), or a URL. For a URL, fetch a read-only copy under the project's ignored `.cache/merge/`; never run upstream scripts or install commands during intake. Do not copy snapshots into the suite: record the source in the merge report instead.

## 2. Discuss the classification with the user

Classification is a conversation, not a silent decision. First judge the source by its **deliverable**, then compare it against every skill in `skills/` and the rules in `shared/` across deliverable, trigger moment, process, completion criteria, and dependencies. Apply the suite-fit rules in `references/classification.md`: a process constraint with no independent deliverable is a mode or shared rule, not a new skill; one-off tools/visualizations/rituals default to reference-only or reject.

Present:

- the closest existing skill(s)/mode(s)/shared rule(s) and the concrete overlap;
- the viable options from `references/classification.md` with trade-offs;
- your recommendation and why.

Use `clarify` in **interview** mode (design-tree frontier rounds): when several decisions share context, ask the whole frontier in one round — numbered questions, each with a recommended answer — wait for the user's answers, then recompute. For a single decision, ask one question with a recommendation. Look up facts yourself; the decisions belong to the user. Do not treat "same responsibility" as automatic grounds for a merge; only call something `duplicate` or `mode` after the user agrees.

## 3. Propose the merge plan

Use `references/proposal-template.md`. The proposal states the agreed classification, alternatives considered, target skill/mode, what to keep vs drop from upstream, trigger/mode/shared changes, files and docs to change, tests to add, and open questions. In `propose` mode, stop here. In `apply` mode, do not touch files until the user explicitly confirms the proposal (for example "apply this plan" or "merge it directly"). If the user only asks to merge without approving the classification, stop at the proposal.

## 4. Apply (after confirmation only)

- Keep `SKILL.md` short; put details in the skill's `references/`. Use `shared/` for rules used by more than one skill and reference them via `references/shared/<file>`; each skill that uses shared rules keeps a relative `shared` symlink inside its `references/` directory to the suite `shared/` directory.
- Write `description` as distinct trigger branches; never reuse synonyms owned by another skill or add generic single-word triggers. Register new modes in `modes`.
- Keep one owner per trigger branch.
- Rewrite upstream prose into concise suite instructions; do not paste whole upstream documents. Compression must preserve effect: keep every concrete rule, default, schema, required output, edge case, and completion criterion; drop only redundant wording and examples, never a behavior the upstream skill relies on. If something is intentionally dropped, state why in the report.
- No vendor snapshots or provenance files: record the upstream project and version in the merge report when known.
- Keep the suite pure skills: do not add dependencies or companion applications. A skill must work from instructions plus the agent's built-in file/search/shell tools; if it mentions an optional project tool (for example a tracker or browser), it must also work through a local/file-based fallback without that application.
- Scripts: default to none. If one is truly necessary, explain what it does and why prompt instructions cannot do it, and get the user's agreement first. Then add it only under `skills/<name>/scripts/` using the standard library, with a test (use `implement` test-first mode). Never execute upstream scripts while merging.
- If the merge spans several skills, use `plan` to turn the proposal into a spec/ticket breakdown before editing.
- Update the `ss` catalog (in `ss`-chosen order, excluding `ss`) when skills are added, renamed, or their descriptions change; update `tests/routing-cases.tsv` for new or changed trigger branches.

## 5. Verify and review

1. For new or changed triggers, record 2–3 example prompts (Chinese and English where relevant) in the proposal/report, add or update matching rows in `tests/routing-cases.tsv`, and run `./scripts/check-routing.sh`.
2. Run from the project root with the suite's bash checks:

   ```bash
   ./scripts/check-routing.sh
   bash tests/install-smoke.sh   # when install, linking, or shared symlinks change
   ```

   Manually verify frontmatter fields, mode entries, reference paths, and catalog consistency; do not add an external tool or application dependency. Fix trigger conflicts in the source; do not weaken checks. Read the upstream skill directly to compare overlap and classification; do not install a second overlapping skill.
3. Review the diff with `review` (change mode): the confirmed proposal is the Spec axis, and the suite conventions plus existing docs are the Standards axis. Fix real findings.
4. Update the README skill table or description when behavior changes. Report changed files and checks.

## 6. Report

Reply in the user's language with: the agreed classification and why, alternatives considered, files/docs changed, which upstream parts were kept or dropped, validation/test results, review outcome, and remaining follow-ups. If anything was rejected or left out, say why.
