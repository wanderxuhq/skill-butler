---
name: clarify
description: "Clarify a plan, design, requirement, or workflow by interviewing the user before any coding. Modes: interview (default), docs (also writes glossary/ADRs), workflow (spec a workflow)."
version: 1.0.0
status: stable
invocation: model
triggers: [clarify, requirement, requirements, grill, interview, 澄清, 需求, 提问, 追问, 问清楚]
aliases: [grilling, grill-me, grill-with-docs, loop-me]
modes: [interview, docs, workflow]
---

# clarify

Goal: resolve every open branch of a plan, decision, or requirement with the user. Do not implement or modify application code.

Read `references/questioning.md` first; read `references/shared/domain-modeling.md` too when docs mode applies.

## Modes

- **interview** (default): relentlessly interview the user about the plan/design. Ask focused questions, one at a time (or a small numbered batch when they belong together); give a recommended answer for each; follow branches until no open decision remains or the user stops.
- **docs**: same interview, and as decisions settle, update the project's `GLOSSARY.md` and ADRs (use existing project locations; if none exist, create them under `docs/`). Keep one term per concept and record why decisions were made.
- **workflow**: interview to spec a workflow the user wants to build: trigger, inputs, steps, outputs, failure cases, human checkpoints, done criteria.

## Completion

Produce a short decision summary in the user's language: settled decisions, explicitly deferred items, and any assumptions. Stop when the remaining questions are all resolved or deferred. Never invent answers the user did not give.
