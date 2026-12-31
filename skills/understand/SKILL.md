---
name: understand
description: "Understand, explain, or diff a codebase with evidence. Modes: graph (build/update knowledge graph), ask, explain, diff, domain, onboard, dashboard; optional figma, knowledge, publish. Use before changing unfamiliar code or analyzing impact."
version: 1.0.0
status: stable
invocation: model
triggers: [understand, explain, codebase, knowledge graph, onboard, onboarding, diff, impact, 理解代码, 代码库, 解释, 解释代码, 架构, 知识图谱, 影响分析]
aliases: [understand-chat, understand-dashboard, understand-diff, understand-domain, understand-explain, understand-figma, understand-knowledge, understand-onboard, understand-publish]
modes: [graph, ask, explain, diff, domain, onboard, dashboard]
---

# understand

Build and use a source-grounded knowledge graph of the codebase. Detailed mode instructions are in `references/modes.md`.

## Modes

- **graph** (default): analyze the codebase and write/update `.ua/knowledge-graph.json` plus a short human summary; include entry points, components, dependencies, call relationships, and source references. Re-run incrementally on changed files.
- **ask**: answer questions about the codebase using the graph first, then cite source files/lines.
- **explain**: deep-dive a file, function, module, flow, or design component with source references.
- **diff**: analyze git diff / PR changes for affected components, behavior changes, and risks.
- **domain**: extract business domains, flows, rules, and terms with evidence.
- **onboard**: generate a new-joiner guide with key paths and reading order.
- **dashboard**: generate/open a local HTML dashboard from the graph if tooling exists; otherwise summarize the graph in Markdown.

## Rules

- Prefer evidence from files and line references; never invent architecture from names alone.
- If a graph is missing or stale, build/update it before answering graph-dependent questions.
- Do not modify application code unless the user separately asks for implementation.
- For optional modes (`figma`, `knowledge`, `publish`) read `references/modes.md` first.
