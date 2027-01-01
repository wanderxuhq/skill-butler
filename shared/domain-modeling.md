# Domain modeling

Use this when terminology, business rules, or hard-to-explain decisions matter. It is the active discipline of challenging terms, inventing edge-case scenarios, and writing decisions down as they crystallize — not just reading a glossary.

## Files

Most repos have one bounded context:

```text
/
├── GLOSSARY.md
├── docs/adr/0001-slug.md
└── src/
```

If `GLOSSARY-MAP.md` exists at the root, the repo has multiple contexts; it points to each context's `GLOSSARY.md` and `docs/adr/`, lists context descriptions, and records relationships between contexts:

```md
# Glossary Map
## Contexts
- [Ordering](./src/ordering/GLOSSARY.md): receives and tracks customer orders
## Relationships
- **Ordering -> Fulfillment**: Ordering emits `OrderPlaced`; Fulfillment consumes it
```

Create files lazily: only when the first term or ADR exists.

`GLOSSARY.md` contains only the glossary, no implementation details or specs:

```md
# <Context Name>

Short description of what this context is and why it exists.

## Language

**Order**:
A request to buy one or more items.
_Avoid_: Purchase, transaction
```

- Be opinionated: pick one term and list alternatives under `_Avoid_`.
- Keep definitions to one or two sentences; define what it IS, not what it does.
- Bold other glossary terms inside definitions.
- Only project-specific concepts belong; general programming concepts do not.
- Group under subheadings when clusters emerge.

## During the session

- **Challenge against the glossary**: when a term conflicts with `GLOSSARY.md`, call it out immediately and ask which meaning is intended.
- **Sharpen fuzzy language**: when the user is vague or overloaded, propose a precise canonical term.
- **Qualify generic nouns**: if an action, event, status, or type would be ambiguous in one context, qualify it with its owner ("Message Action", not "Action"). Across contexts, leave it bare.
- **Discuss concrete scenarios**: invent edge-case scenarios that force precision about boundaries between concepts.
- **Cross-reference with code**: check whether the code agrees with what the user says; surface contradictions.
- **Update `GLOSSARY.md` inline** the moment a term is resolved; do not batch it.
- For multiple contexts, infer which context the topic belongs to from `GLOSSARY-MAP.md`; if unclear, ask.

## ADRs

Offer an ADR only when all three are true:

1. **Hard to reverse**: changing your mind later has a meaningful cost.
2. **Surprising without context**: a future reader will wonder why it was done this way.
3. **A real trade-off**: there were genuine alternatives, and one was chosen for specific reasons.

If any condition is missing, skip the ADR. Typical qualifiers: architectural shape, integration patterns between contexts, lock-in technology choices, boundary/scope decisions, deliberate deviations from the obvious path, constraints not visible in code, non-obvious rejected alternatives.

Format — `docs/adr/0001-slug.md`, numbered sequentially from the highest existing number:

```md
# Short title of the decision

1–3 sentences: what is the context, what was decided, and why.
```

Optional sections only when they add real value: **Considered Options** (rejected alternatives worth remembering), **Consequences** (non-obvious downstream effects). Most ADRs are one paragraph.

When code moves on from an ADR, write a new ADR, list the old approach under Considered Options ("we did this and dropped it because..."), and delete the old ADR (archive it separately only if the project keeps historical records). Delete any ADR that no longer meets the bar.
