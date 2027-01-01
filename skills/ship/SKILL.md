---
name: ship
description: "Prepare finished changes for delivery: pre-ship checks, change summaries for review or handoff, changelogs, and release notes. Use when asked to ship, write a change summary, update the changelog, or draft release notes."
version: 1.0.0
status: stable
invocation: model
triggers: [ship, ship it, release, release notes, changelog, change log, change summary, handoff summary, delivery summary, 发布, 发版, 发布说明, 变更日志, 变更摘要, 交付说明]
---

# ship

Turn finished code changes into accurate delivery artifacts. Do not implement behavior changes or silently fix findings; route those through `implement` or `review` first. Read `references/templates.md` for change-summary, changelog, and release-note formats.

## Workflow

1. **Inspect the change and conventions**: confirm the change scope, linked issue or spec, and checks already run. Read the project's contributing guide, review/handoff conventions, and changelog format before drafting; follow them over the templates.
2. **Run the pre-ship check**:
   - Requested changes are complete; open review findings are addressed or explicitly left.
   - Relevant checks have run; state exact commands/results and anything not run.
   - The change set has no secrets, debug logs, temporary files, or unrelated edits.
   - User-facing behavior or config changes are reflected in docs or changelog when the project expects it.
3. **Draft the artifacts that apply**:
   - Change summary for reviewers or handoff: what changed and why, how it was verified, risks and rollback, linked issue or spec.
   - Changelog or release notes only when the project keeps one or the user asks; use its format and include user-facing changes, not an exhaustive file list.
4. **Report what was drafted, exact checks run, and anything skipped or unverified.** Return drafts by default; do not publish or run external delivery steps unless the user explicitly asks.

## Completion

Artifacts follow project conventions and the actual changes; every claim is verified; skipped checks and risks are stated.
