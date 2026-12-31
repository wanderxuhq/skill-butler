# Understand modes

Store the knowledge graph at `.ua/knowledge-graph.json` unless the project already has a convention (then use it). The graph is JSON with components, files, symbols, dependencies, and evidence.

## graph

1. Map the repo root, entry points, packages, configs, and existing docs.
2. Scan source files for symbols, imports, calls, routes, jobs, and external dependencies.
3. Write/update `.ua/knowledge-graph.json`; re-analyze only changed files on later runs.
4. Summarize the most connected components and key paths with source references.

## ask / explain

Load `.ua/knowledge-graph.json` if present. Start from graph matches, verify in source, answer with file/line evidence. If no graph exists, inspect directly or build one first.

## diff

Use the merge-base or user-provided base, map changed files to graph components, list affected behavior, callers, and risks. Name what is speculation vs proven by code.

## domain

Extract domain entities, terms, invariants, flows, and edge cases; cite files and note inconsistencies.

## onboard

Produce a reading path: project purpose, setup, main entry points, key modules, test strategy, where to start a change.

## dashboard

If local UI tooling is available, generate/open it; otherwise output a Markdown overview from the graph. Do not publish anything externally.

## Optional modes

- **figma**: analyze a Figma file via its API (requires a token) into a design graph of pages/components/tokens.
- **knowledge**: analyze a Markdown wiki/knowledge base into a topic/entity graph.
- **publish**: export/share a graph only after explicit user authorization; never upload code or secrets without consent.
