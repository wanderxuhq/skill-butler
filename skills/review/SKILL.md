---
name: review
description: "Review code, a change, a whole repo, or architecture. Modes: change (Standards + Spec two-axis review), senior (quality review), repo (whole-repo audit), architecture (deep-module deepening opportunities). Finds concrete issues; does not edit unless asked."
version: 2.0.0
status: stable
invocation: model
triggers: [review, code review, audit, 审查, 评审, 检查代码, 代码审查, 审计, 架构改进]
aliases: [code-review, ponytail-review, ponytail-audit, improve-codebase-architecture, codebase-design, domain-modeling]
modes: [change, senior, repo, architecture]
---

# review

Read `references/shared/review-standards.md` first. Mode details, including output formats, are in `references/modes.md`. Use `references/shared/deep-module-vocab.md` and `references/shared/domain-modeling.md` when judging architecture or domain rules.

## Modes

- **change** (default): two-axis review of changes since a fixed point (commit, branch, tag, or merge-base). **Standards** asks whether the change follows documented repo standards plus the smell baseline; **Spec** asks whether it faithfully implements the originating issue/spec. Pin and validate the fixed point, find both sources, and run the two axes in parallel sub-agents when available. Report `## Standards` and `## Spec` separately; never rerank findings across axes.
- **senior**: quality review of a named change (or uncommitted changes / last commit if none named) as the senior developer who gets paged when it breaks. Read the diff plus the connected code, callers, tests, and README; trace the real flow; judge against the project's expected load. Order: correct, safe, holds under load, tested, fast, lean. Report in plain language with a verdict.
- **repo**: whole-repo audit. Map the repo first (README, build/deploy config, dependencies, entry points, tests), state the assumed load, then rank concrete findings; at most 20 findings, and say which parts were not read. Report only, never edits.
- **architecture**: scan for **deepening opportunities** — shallow modules, leaky seams, scattered rules, hard-to-test boundaries. Scope by user direction or recent hot spots in `git log`, read the project glossary and ADRs, and apply the deletion test. Present candidates in a Markdown report (no HTML files) with a top recommendation; once the user picks one, use `clarify` (with domain modeling) to explore the design. Do not implement.

## Output

Default is report-only; only edit files when the user explicitly asks. Group single-axis findings as **Must fix / Should fix / Nice to have** (skip empty groups), numbered continuously, at most 20; each finding needs location, what it is, a concrete failure case, the smallest fix, and what happens if skipped. End with a one-line verdict and `Not checked:`. Mode-specific report formats in `references/modes.md` take precedence.
