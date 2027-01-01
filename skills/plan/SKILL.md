---
name: plan
description: "Turn a discussion, requirement, or large goal into a spec, tracer-bullet tickets, a decision map (wayfinder), or a triage outcome/agent brief. Modes: spec, tickets, wayfinder, triage."
version: 1.0.0
status: stable
invocation: model
triggers: [plan, spec, ticket, tickets, wayfinder, triage, breakdown, break into tasks, scheduling, planning, 规格, 计划, 拆解, 拆任务, 排期, 分诊]
modes: [spec, tickets, wayfinder, triage]
---

# plan

Turn fuzzy work into an actionable planning artifact. Do not implement code. Output in the user's language.

Read `references/templates.md` for spec and ticket templates, `references/wayfinder.md` for wayfinder, and `references/triage.md` for triage.

Trackers: if the project configures an issue tracker (or its docs name one), use it. Otherwise use local markdown: specs at `docs/specs/<slug>.md`, tickets at `.scratch/<feature-slug>/issues/<NN>-<slug>.md` (one file per ticket), triage items at `.scratch/triage/<slug>.md`, wayfinder maps at `docs/wayfinder/<slug>.md`. Never require a tracker application.

## Modes

- **spec** (default): synthesize the current conversation into a spec; do not interview again. Explore the repo if you have not already, use the project glossary and ADRs. Sketch the test seams (prefer existing seams, the highest seam possible, ideally one new seam) and check them with the user. Write the spec with Problem Statement, Solution, User Stories (a long numbered "As an <actor>, I want a <feature>, so that <benefit>" list covering all aspects), Implementation Decisions (modules/interfaces, technical/architectural decisions, schema, API contracts, interactions; no file paths or code snippets except decision-rich prototype snippets), Testing Decisions (what makes a good test — external behavior only, modules tested, prior art), Out of Scope, and Further Notes. Publish to the tracker with `ready-for-agent` when available, otherwise write `docs/specs/<slug>.md`.
- **tickets**: if the user passes a reference (spec path, issue number, or URL), fetch it and read its full body and comments. Break a spec, plan, or conversation into thin vertical tracer-bullet tickets. Each ticket cuts a narrow but complete path through every layer, is demoable or verifiable alone, fits one fresh context window, and declares what blocks it. Prefactor work comes first. Wide mechanical refactors use expand–contract batches instead of vertical slices. Draft the breakdown (title, blocked by, what it delivers), quiz the user on granularity and blocking edges, iterate until approved, then publish one file per ticket under `.scratch/<feature-slug>/issues/` in dependency order (or one issue per ticket in the tracker, using native blocking links). Never close or modify the parent issue.
- **wayfinder**: for work larger than one agent session, chart a shared map of decision tickets and resolve them one at a time until the way is clear. Follow `references/wayfinder.md`: destination first, map as index, fog of war vs out of scope, ticket types, one ticket per session. Planning by default; do not just do the work.
- **triage**: move issues and external change proposals through a state machine — categorise (`bug` / `enhancement`), verify claims, grill if needed, and produce either an agent-ready brief, a human brief, needs-info notes, or a wontfix close. Follow `references/triage.md`. Do not change code.

## Completion

Write the artifact (or return it directly if file writing was not requested), list assumptions/open questions, and suggest the next skill — usually `implement` (spec mode or task mode), `clarify` if the user still needs to decide, or `review` after implementation.
