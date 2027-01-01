# Ship templates

Use the repository's existing conventions first; these are fallbacks. Omit empty sections.

## Commit message

```text
<imperative summary, <= 72 chars where practical>

<why the change is needed and any notable effect>
```

- If the repo uses Conventional Commits or another convention, follow it exactly.
- Keep one logical change per commit when history can stay clean; call out breaking changes in the repo's usual way.

## PR / MR description

```markdown
## Summary
<what changed and why, 1-3 bullets>

## How tested
- `<command>` — <result>

## Risks / rollback
<user-visible risk, migration or rollback note; omit if none>

## Refs
<issue or spec link>
```

## Changelog and release notes

- Use the project's existing format (for example Keep a Changelog) and existing entry style.
- Group user-facing changes under Added / Changed / Fixed / Removed / Security; omit empty groups and internal-only churn.
- One line per change; link issues or PRs when that is the repo convention.
- Do not invent a version number or date; follow the project's release process.
- Release notes open with the headline change; put breaking changes and upgrade steps first when present.

## Pre-ship checks

Use the repository's own commands (package scripts, Makefile, CI config). Report each command and result, and list checks not run rather than implying they passed.
