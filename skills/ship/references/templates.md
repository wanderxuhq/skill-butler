# Ship templates

Use the project's existing conventions first; these are fallbacks. Omit empty sections.

## Change summary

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

- Use for review requests, handoff notes, and release documentation when no project template exists.

## Changelog and release notes

- Use the project's existing format (for example Keep a Changelog) and existing entry style.
- Group user-facing changes under Added / Changed / Fixed / Removed / Security; omit empty groups and internal-only churn.
- One line per change; link issues or change records when that is the project convention.
- Do not invent a version number or date; follow the project's release process.
- Release notes open with the headline change; put breaking changes and upgrade steps first when present.

## Pre-ship checks

Use the project's own commands (package scripts, Makefile, CI config). Report each command and result, and list checks not run rather than implying they passed.
