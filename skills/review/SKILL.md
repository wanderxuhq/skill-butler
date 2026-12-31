---
name: review
description: "Review code, a change, a whole repo, or architecture. Modes: change (spec + standards review), senior (quality review), repo (whole-repo audit), architecture (deepening opportunities). Finds concrete issues, does not edit unless asked."
version: 1.0.0
status: stable
invocation: model
triggers: [review, code review, audit, 审查, 评审, 检查代码, 代码审查, 审计, 架构改进]
aliases: [code-review, ponytail-review, ponytail-audit, improve-codebase-architecture, codebase-design, domain-modeling]
modes: [change, senior, repo, architecture]
---

# review

Read `references/shared/review-standards.md` first. Use `references/shared/deep-module-vocab.md` and `references/shared/domain-modeling.md` when judging architecture or domain rules. See `references/modes.md` for mode details.

## Modes

- **change** (default): review changes since a fixed point (commit, branch, tag, or merge-base). Run two axes: **Standards** (does the change follow the repo's documented standards?) and **Spec** (does it match what the issue/spec asked for?). Report both sides.
- **senior**: quality review of a change — logic, safety, real load, risky code without tests, slow paths, and code that should be deleted. Read the connected code, not only the diff.
- **repo**: whole-repo audit with ranked findings; make no edits.
- **architecture**: scan the codebase for deepening opportunities (shallow wrappers, leaky interfaces, scattered rules, awkward seams). Present candidates; if the user picks one, hand off to `clarify` or `plan`.

## Output

Group findings as Must fix / Should fix / Nice to have (skip empty groups), at most 20, numbered continuously. For each: location, what it is, concrete failure case, smallest fix, and what happens if skipped. End with a one-line verdict and `Not checked:`. Default is report-only; only edit code when the user explicitly asks.
