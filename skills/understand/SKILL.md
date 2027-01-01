---
name: understand
description: "Understand, explain, diff, or map the domain of a codebase with source evidence. Modes: graph (build/update knowledge graph), ask, explain, diff, domain, onboard. Prompt-only: no scripts, APIs, or cloud calls."
version: 1.0.0
status: stable
invocation: model
triggers: [understand, explain, codebase, knowledge graph, onboard, onboarding, diff, impact, explain code, understand code, architecture, impact analysis, 理解代码, 代码库, 解释, 解释代码, 架构, 知识图谱, 影响分析]
modes: [graph, ask, explain, diff, domain, onboard]
---

# understand

Build and use a source-grounded knowledge graph of the codebase, or answer directly from source when no graph exists. Follow the detailed instructions for each mode in `references/modes.md`; graph schema, ID/node/edge conventions, analysis phases, and domain graph rules live in `references/graph-schema.md`.

Use only the file, search, and shell tools available in the current environment. Do not introduce scripts, external APIs, or cloud calls for this skill. Never invent architecture from names alone.

## Modes

- **graph** (default): analyze the codebase and write/update a knowledge graph JSON (`knowledge-graph.json`) plus a short human summary. Include entry points, components, files, symbols, dependencies (imports, calls, routes, jobs), and source references.
- **ask**: answer a question about the codebase using the graph first, then verify in source and cite file/line evidence.
- **explain**: deep-dive a file, function, module, flow, or design component: purpose, layer, internal parts, incoming/outgoing relationships, inputs/outputs, design decisions.
- **diff**: analyze a supplied change set (changed files, patch, or before/after copy) for affected components, behavior changes, and risks.
- **domain**: extract business domains, flows, steps, rules, and terms with evidence; note inconsistencies.
- **onboard**: generate a new-joiner guide with key paths, architecture, concepts, guided tour, and reading order.

## Rules

- Evidence first: cite files and line ranges; distinguish what the graph/source proves from speculation. Re-check stored line numbers against current source and refresh stale graph parts before answering graph-dependent questions.
- If the graph is missing, inspect directly or build it first. If a query target is ambiguous, list the candidates and ask.
- Do not modify application code unless the user separately asks for implementation.
- Do not upload or publish code, graphs, or secrets anywhere.
