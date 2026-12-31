---
name: plan
description: "Turn a discussion, requirement, or large goal into a spec, tracer-bullet tickets, a decision map, or a triage queue. Modes: spec, tickets, wayfinder, triage."
version: 1.0.0
status: stable
invocation: model
triggers: [plan, spec, ticket, tickets, wayfinder, triage, 规格, 计划, 拆解, 拆任务, 排期, 分诊]
aliases: [to-spec, to-tickets, wayfinder, triage]
modes: [spec, tickets, wayfinder, triage]
---

# plan

Turn fuzzy work into an actionable planning artifact. Do not implement code.

Read `references/templates.md` for the output shapes.

## Modes

- **spec** (default): synthesize the current conversation into a spec — problem, goals, non-goals, constraints, acceptance criteria, risks, and open questions. Do not interview again unless a critical ambiguity would make the spec wrong; list assumptions instead. Publish to the project's issue tracker if configured, otherwise write `docs/specs/<slug>.md`.
- **tickets**: break a spec, plan, or conversation into thin vertical tracer-bullet tickets. Each ticket has a clear outcome, acceptance check, and blocking edges (what must finish first). Write `docs/tickets/<slug>.md` or native tracker tickets.
- **wayfinder**: for work larger than one agent session, create a shared map of decision tickets in `docs/wayfinder/<slug>.md`; solve one decision at a time and update the map as uncertainty clears.
- **triage**: process issues or external PRs through triage states: categorize, verify, optionally clarify, and write an agent-ready brief. Do not change code.

## Completion

Write the artifact (or return it directly if file writing is not requested) and list assumptions, open questions, and suggested next skill (usually `implement`, or `clarify` if the user still needs to decide).
