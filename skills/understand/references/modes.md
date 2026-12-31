# Understand modes

Data directory: use the project's existing `.understand-anything/` if present, otherwise `.ua/`. The graph is `knowledge-graph.json` in that directory. There are no scripts: use file read/search/project tools, and cite evidence for every claim.

## graph

1. Map the repo root, entry points, packages, configs, existing docs, and test layout.
2. Scan source files for components, symbols, imports, calls, routes, jobs, data models, and external dependencies.
3. If no graph exists: build the full graph. If a graph exists and its recorded commit equals HEAD, ask the user whether to (a) rebuild fully, (b) refresh incrementally, or (c) do nothing. If files changed since the recorded commit, re-analyze only changed files and their direct neighbors, then merge into the existing graph.
4. Write `knowledge-graph.json`: include `projectRoot`, `commit`, generated metadata, and nodes/edges (or components/dependencies/calls) with `id`, `type`, `name`, `filePath`, line range where available, and evidence. Include a `meta` section listing warnings and skipped/unmapped areas.
5. Summarize the most connected components, key flows, entry points, and source references for the user.

## ask

1. If `knowledge-graph.json` exists, find matching nodes and expand one hop (incoming/outgoing relationships) to get context. Check freshness warnings (committed/working-tree changes since generation).
2. Verify every cited fact in current source; use current line numbers.
3. Answer with specific evidence and point out gaps or unmapped concepts. If the graph is missing, inspect directly (or build the graph first when the question is broad). If no unique target matches, list ranked candidates and ask which one is meant.

## explain

1. Resolve the target from an exact node id, unique name, file path, or `file:function`; if ambiguous, list candidates.
2. Use the graph neighborhood (callers, callees, imports, data, routes) and read the target's source file around the cited lines. Verify the graph is current; prefer live source when stale.
3. Explain in context: purpose, architectural layer, internal parts, incoming and outgoing relationships, inputs and outputs, important design decisions or constraints. Cite specific locations and distinguish graph evidence from observations in current source.

## diff

1. Determine scope: default is staged + unstaged + untracked project files; also support staged only, a branch base (`<base>...HEAD`), or a PR/supplied list of changed paths (include old and new paths for renames). Exclude generated analysis artifacts.
2. Read the actual diff. If a knowledge graph exists, map changed paths to graph nodes/components and collect one-hop affected neighbors (callers, importers, dependent routes/jobs). If no graph exists, use search over the codebase to find callers/importers.
3. Report: changed components, affected components, layers, and concrete risks; cite the changed code and supporting relationships. List unmapped files explicitly and include any freshness/completeness warnings. State what is proven by code vs. what is a risk hypothesis.

## domain

1. If a knowledge graph exists, derive from it; otherwise do a lightweight scan (entry points, routes, jobs, data models, docs, sampled modules).
2. Extract business domains, flows (ordered steps), rules/invariants, actors, and domain terms. Cite files/lines for each; note contradictions or gaps.
3. Output a readable domain map (Markdown tables/sections are fine) and, if the user wants an artifact, optionally write `.ua/domain-graph.json` with the same structure. Do not implement code.

## onboard

1. Generate a guide using the architecture, key concepts, a guided tour, and a component/file map. If the user supplied a focus or role, rank and expand the most relevant parts first.
2. Include: project overview; architecture at a glance; key concepts/domain terms; recommended reading order; component/file map; complexity hotspots and where to be careful.
3. Cite source locations and relationships. Note missing coverage instead of guessing. Save to `docs/UA_ONBOARDING.md` only if requested.
