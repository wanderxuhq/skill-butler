---
name: clarify
description: "Clarify a plan, design, requirement, or workflow by interviewing the user before any coding. Modes: interview (default, design-tree frontier rounds), docs (also updates glossary/ADRs), workflow (spec a recurring workflow)."
version: 2.0.0
status: stable
invocation: model
triggers: [clarify, requirement, requirements, grill, interview, 澄清, 需求, 提问, 追问, 问清楚]
aliases: [grilling, grill-me, grill-with-docs, loop-me]
modes: [interview, docs, workflow]
---

# clarify

Goal: reach a shared understanding of a plan, decision, requirement, or workflow before coding. Do not implement or modify application code.

Read `references/questioning.md` first. Read `references/shared/domain-modeling.md` too when docs mode applies, and `references/workflow.md` when workflow mode applies.

## Modes

- **interview** (default): interview the user relentlessly along a **design tree**. In each round, ask the whole **frontier** — every decision whose prerequisites are settled — numbered, each with a recommended answer; then wait for answers before the next round. Look up facts yourself; the decisions belong to the user. Do not act until the user confirms you have reached a shared understanding.
- **docs**: the same interview, and as decisions settle update the project's `GLOSSARY.md` and ADRs inline (use existing project locations; create lazily). Challenge conflicting terms, sharpen vague language, and offer an ADR only when it meets the bar in domain-modeling.
- **workflow**: the same interview aimed at specifying recurring workflows (loops). Follow `references/workflow.md`; produce `workflows/*.md` specs, maintain `NOTES.md`, and use trigger / checkpoint / push-right / brief vocabulary. A spec is done when an implementer agent could build it without asking a question.

## Completion

Produce a short decision summary in the user's language: settled decisions, explicitly deferred items, assumptions, and the frontier (if anything remains). Stop when the frontier is empty or the user stops. Never invent answers the user did not give.
