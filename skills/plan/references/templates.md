# Planning templates

## Spec

```markdown
# <title>

## Problem Statement
The problem the user is facing, from the user's perspective.

## Solution
The solution, from the user's perspective.

## User Stories
1. As an <actor>, I want a <feature>, so that <benefit>.
   (Long numbered list covering all aspects of the feature.)

## Implementation Decisions
- Modules/interfaces built or modified
- Technical clarifications, architectural decisions, schema changes, API contracts, interactions
(No file paths or code snippets. Exception: a prototype snippet that encodes a decision precisely —
state machine, reducer, schema, type shape — trimmed to decision-rich parts and noted as from a prototype.)

## Testing Decisions
- What makes a good test (external behavior only, not implementation details)
- Which modules will be tested
- Prior art for similar tests in the codebase

## Out of Scope
What this spec deliberately does not cover.

## Further Notes
Anything else worth recording.
```

## Tracer-bullet tickets

Draft first, ask the user about granularity, blocking edges, and whether to merge or split tickets. Publish one file per ticket numbered from `01`, blockers first, so dependencies have lower numbers. Local template:

```markdown
# <NN>: <Ticket title>

**What to build:** the end-to-end behaviour this ticket makes work, from the user's perspective — not a layer-by-layer implementation list.

**Blocked by:** the numbers/titles of tickets that gate this one, or "None (can start immediately)".

**Status:** ready-for-agent

- [ ] Acceptance criterion 1
- [ ] Acceptance criterion 2
```

Tracker version: one issue per ticket in dependency order, with Parent (optional), What to build, Acceptance criteria, and Blocked by (use native blocking links when available; omit the section if set natively). Avoid file paths and code snippets for the same reasons as the spec.

Wide refactor sequence (expand–contract):

- **Expand**: add the new form beside the old so nothing breaks.
- **Migrate**: move call sites over in batches sized by blast radius (package, directory); each batch is blocked by expand, and CI stays green because the old form still exists.
- **Contract**: delete the old form once no caller remains, blocked by every migrate batch.

If batches cannot stay green alone, keep the sequence but verify them together as one combined change that all block a final integrate-and-verify ticket.
