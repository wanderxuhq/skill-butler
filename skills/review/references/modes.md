# Review modes

## change

Two-axis review of a named change set.

### 1. Pin the change scope

Use the scope the user supplies: a list of changed files/paths, a patch or unified diff, a before/after directory or snapshots, or a described change. If none is named, ask or use the files changed in the current session when known. Verify the scope exists and is non-empty — fail here, not inside the axes. List the files and changed regions; for a patch include old and new paths for renames. Do not assume version control is available.

### 2. Find the spec source

In order: issue/spec references in the user's request or change notes, a path the user passed, a spec under `docs/`, `docs/specs/`, `specs/`, or `.scratch/` matching the feature. If none is found, ask; if the user says there is none, skip the Spec axis and report "no spec available".

### 3. Find the standards sources

Search the repo for every file documenting how code should be written; include `CODING_STANDARDS.md` / `CONTRIBUTING.md` when present. On top of them, the Standards axis always carries this **smell baseline** (Fowler, _Refactoring_ ch.3). Two rules: the repo overrides the baseline where it endorses a smell; every smell is a labelled judgement call ("possible Feature Envy"), never a hard violation. Skip anything tooling already enforces.

- **Mysterious Name**: name doesn't reveal what it does → rename; if no honest name comes, the design is murky.
- **Duplicated Code**: same logic shape in more than one hunk/file → extract, call from both.
- **Feature Envy**: method reaches into another object's data more than its own → move it to that data.
- **Data Clumps**: same few fields/params travel together → bundle into one type.
- **Primitive Obsession**: primitive/string standing in for a domain concept → give the concept a small type.
- **Repeated Switches**: same switch/if-cascade on the same type recurs → polymorphism or one shared map.
- **Shotgun Surgery**: one logical change forces scattered edits across files → gather what changes together.
- **Divergent Change**: one module edited for several unrelated reasons → split so each changes for one reason.
- **Speculative Generality**: abstraction/params/hooks for needs the spec doesn't have → delete.
- **Message Chains**: long `a.b().c().d()` navigation → hide behind one method on the first object.
- **Middle Man**: mostly delegates onward → cut it, call the real target.
- **Refused Bequest**: subclass ignores/overrides most of what it inherits → composition instead of inheritance.

### 4. Run both axes in parallel

When subagents are available, start both with fresh contexts in parallel; otherwise run two separate passes and keep the notes apart.

- **Standards prompt**: change scope (file list and/or patch path) + standards source list + the smell baseline pasted in full. Ask for per file/hunk: (a) documented-standard violations citing file + rule; (b) baseline smells named and quoted. Distinguish hard violations from judgement calls; repo standard overrides baseline; skip tooling-enforced.
- **Spec prompt**: change scope (file list and/or patch path) + spec path/contents. Ask for: (a) requirements missing or partial; (b) behavior not asked for (scope creep); (c) requirements that look implemented but wrong. Quote the spec line for each finding.

### 5. Aggregate

Report under `## Standards` and `## Spec`, verbatim or lightly cleaned. Do not merge or rerank findings across axes. End with one line: findings count per axis and the worst issue within each axis (if any).

## senior

Review a named change set (changed files, patch/diff, before/after copy, or described change; if nothing named, review changes made in the current session or ask for scope) like the senior developer who will be paged when it breaks.

1. **Understand first**: read the changed files and the patch/diff if supplied, then the code they touch — callers of changed functions, functions it calls, tests, README. Trace the real flow. When a signature or return value changes, grep every caller. Find expected load (README, deploy config) and say which load you assumed.
2. **Look for**: bugs (wrong result, crash, missed edges, caller broken by the change, fix applied in one caller while the shared function stays broken); at every limit, try values just below and just above it and check results against the rule the code follows, not only the ticket's examples; risk (security, data loss); scale (races, per-process state, unbounded growth, N+1, O(n²)); missing tests on risky logic; real slowdowns; lean findings (delete, reuse, stdlib, yagni, merge, split by job, never by line count).
3. **Check before reporting**: every finding needs a concrete case ("this input leads to this wrong result"); re-read the code to confirm; `shortcut:` comments naming a limit are decisions unless load crosses them; propose the smallest fix, preferring deletion; no style taste.
4. **Output**: plain language, short sentences, explain technical terms the first time. Start with `What this change does:` in 2–3 sentences. Then findings in **Must fix / Should fix / Nice to have** (skip empty groups), numbered across groups; each has **What this is**, **Problem**, **Fix**, **If we skip it**. End with `Verdict: ...`, `Lean: -<N> lines possible.` when lean findings exist, and `Not checked: ...` if something mattered. Nothing found: brief summary + `Looks good. Ship.`

## repo

Whole-repo audit, one-shot report, no edits.

1. **Map first**: audit the named folder/package or whole repo. Read README, deploy/build config, dependency list, entry points (main, routes, handlers, jobs, CLI), tests. State the assumed load. Trace main flows end to end; read input, money, auth, data writes, jobs, shared state fully. On big repos go deep where mistakes cost most, and say what you did not read.
2. **Look for**: same priority order as senior; include "same rule applied differently in two places", callers that disagree with return values, grep the whole tree before calling code unused, unused flags/config, duplicates.
3. **Output**: `What this repo does:` (2–3 sentences) + assumed load; findings in the three groups, numbered, at most 20 (say how many smaller ones were left out), four parts each; end with `Verdict:`, `Lean: -<N> lines, -<M> dependencies possible.` when applicable, `Not checked:`. Healthy result: `Healthy. Nothing to fix.` + what was checked.

## architecture

Scan the codebase for **deepening opportunities** — refactors that turn shallow modules into deep ones, improving testability and navigability. Use the vocabulary in `references/shared/deep-module-vocab.md` (module, interface, depth, seam, adapter, leverage, locality) and the domain language in `GLOSSARY.md`; respect ADRs.

1. **Scope before scan (YAGNI)**: if the user named a direction, take it; otherwise find hot spots from recently modified files, changelog/issues/notes, or areas that keep coming up, state how you picked them, and weight those. Read `GLOSSARY.md` and relevant ADRs first.
2. **Explore**: walk the codebase (subagent with fresh context when available) and note friction: understanding one concept requires bouncing between small modules; shallow modules whose interface is nearly as complex as the implementation; pure functions extracted for testability while bugs hide in how they're called (no locality); tightly coupled modules leaking across seams; untested or hard-to-test areas. Apply the **deletion test**: would deleting it concentrate complexity or just move it? Concentrating means it earns its keep; vanishing means pass-through.
3. **Report (Markdown, no HTML files)**: for each candidate — **Files**, **Problem**, **Solution**, **Before/After** (a short text diagram or description showing the shallow shape and the deepened shape), **Benefits** (locality, leverage, testability), **Recommendation strength** (`Strong` / `Worth exploring` / `Speculative`). End with a **Top recommendation**. If a candidate contradicts an ADR, mark it clearly and only include it when the friction is real enough to revisit the ADR. Do not propose interfaces yet. Ask: "Which would you like to explore?"
4. **Follow-through**: when the user picks one, use `clarify` with domain modeling (design tree, frontier rounds) to sharpen constraints, dependencies, the module shape, what sits behind the seam, and surviving tests. As decisions settle: update `GLOSSARY.md` inline for new/sharper terms; offer an ADR only when the bar in domain-modeling is met; if alternative interfaces are wanted, run the "design it twice" pattern from deep-module-vocab (3+ parallel designers with different constraints, compare on depth, locality, seam placement, recommend). Do not implement code in this mode.
