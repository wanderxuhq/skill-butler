---
name: ship
description: "Prepare finished changes for delivery: pre-ship checks, commit messages, PR/MR descriptions, changelogs, and release notes. Use when asked to ship, prepare a pull request, write a commit message, or draft release notes."
version: 1.0.0
status: stable
invocation: model
triggers: [ship, ship it, release, release notes, changelog, change log, pr description, pull request description, prepare pr, write pr, commit message, open pr, 发布, 发版, 发布说明, 变更日志, 提交信息, pr 描述, 写 pr, 准备 pr, 提交 pr, 提 pr]
---

# ship

Turn finished code changes into accurate delivery artifacts. Do not implement behavior changes or silently fix findings; route those through `implement` or `review` first. Read `references/templates.md` for commit, PR, changelog, and release-note formats.

## Workflow

1. **Inspect the change and conventions**: confirm the base/diff, linked issue or spec, and checks already run. Read the repo's contributing guide, PR template, commit style, and changelog format before drafting; follow them over the templates.
2. **Run the pre-ship check**:
   - Requested changes are complete; open review findings are addressed or explicitly left.
   - Relevant checks have run; state exact commands/results and anything not run.
   - The diff has no secrets, debug logs, temporary files, or unrelated edits.
   - User-facing behavior or config changes are reflected in docs or changelog when the repo expects it.
3. **Draft the artifacts that apply**:
   - Commit message(s) matching repo style: imperative subject, why and impact in the body when not obvious.
   - PR/MR description: what changed and why, how it was verified, risks and rollback, linked issue or spec.
   - Changelog or release notes only when the repo keeps one or the user asks; use its format and include user-facing changes, not a commit dump.
4. **Run git or remote actions only when asked**: return drafts by default. Run commit, push, PR creation, or tagging commands only when the user explicitly asks or confirms; never force-push or rewrite shared history without an explicit request.
5. Report what was drafted or executed, exact checks run, and anything skipped or unverified.

## Completion

Artifacts follow repo conventions and the actual diff; every claim is verified; skipped checks and risks are stated.
