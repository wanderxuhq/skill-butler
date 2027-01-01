# Project and library documentation

The target state for a documentation site or project docs. Every gap is a finding; every change moves the docs toward it. Applies to any language and docs tool.

## Vocabulary

Use these words in one sense each:

- **Learn**: the reader's first journey through the library. Names the problems it solves, then teaches every **concept** in **learning-graph** order.
- **Quick start**: the shortest path from install to working code for one **mode** of use.
- **Mode**: a distinct way to use the library (CLI vs library API; one framework among several).
- **Guide**: one task, titled the way a developer searches for it.
- **Reference**: one **entry** per public export, written by hand.
- **Concept**: an idea a reader must hold to use the library; its **home** is a heading in Learn.
- **Learning graph**: concepts as nodes, edge A → B when B makes sense only after A. It has no cycles.
- **Forward mention**: a mention of a concept before its home in reading order (a cycle to remove).
- **Home**: the one place a fact lives; everything else links there.
- **Entry**: the Reference heading for one export; its anchor is the export's name.
- **Aside**: a collapsible block in Learn for depth a first-time reader can skip.
- **Fold**: lines of an example hidden until the reader expands them.

## Sections and the one-home rule

| Section | Owns | Links out to |
|---|---|---|
| Learn | what each concept is, why it exists, the order to learn it | Reference on every export mention |
| Guides | steps and choices of one task | Learn for concepts, Reference for exports |
| Reference | what each export does | Learn for the concept behind it |

A fact lives in exactly one home. Other pages link there with at most a one-line gloss. Changing a behavior is then a one-place edit and the docs cannot contradict themselves.

Every **mode** has a **quick start**, first in navigation, before Learn. A quick start takes the shape of a Guide: it ends in working, checked code and teaches nothing; every concept links to its home in Learn and every export to its entry. Quick starts, Learn, and Reference are complete; Guides are extra and never needed for completeness.

## Learn

1. Map the **learning graph** in working notes (not part of the docs output): every concept and which concepts it needs first. It has no cycles; forward mentions are costs to remove.
2. Order sections: group related concepts; go broad first for the shape of the whole; go deep later; go deep early on a concept that unlocks most of the rest. The first section names the problems the library solves and is the only place that sells.
3. Every section runs the **problem-first arc** (an arc, not a fixed template): the problem the reader tries to solve (show code that hurts without the concept) → the concept by its glossary term (link prerequisites) → the concept working in a concise example → what it unlocks.
4. Put skippable depth and edge cases in an **aside** (collapsible, closed by default).
5. Each concept's home is a heading with a stable anchor; pages link to it from Reference, Guides, and other Learn sections.

## Guides

- Choose topics from real questions (issues, discussions, chat, search terms), not by walking the API.
- Shape: (1) end result in one or two lines; (2) what it assumes, linking Learn sections; (3) steps with code, one action per step; (4) the complete result as a full checked example, folded where long.
- A Guide explains no concept: link to Learn; link every export mention to its entry.

## Reference

- Each public export has exactly one hand-written entry, anchored at the export's name.
- Entry contents: signature as a checked code block; parameters, return value, errors; at least one link to the Learn concept behind it. Why and teaching live in Learn.
- Config files, CLI flags, and environment variables also get hand-written entries, with coverage checked against where their options are defined.
- **Coverage check both ways** using the language's tooling (compiler, module graph): every public export has an entry, and every entry names a live public export. "Public" means exposed to users, not every source symbol. Never derive entries from doc comments.

## Examples

- Docs are code-heavy; every example shows the problem and nothing else. Fold imports, setup, and already-seen types instead of deleting them.
- Every code block is checked by the project's compiler/type checker against current source: either checked in place by the docs tool or included from a real tested file. Running is a bonus.
- Explicitly mark the only skipped blocks: shell commands, program output, pseudo-code.

## Links and redirects

- Learn and Guides: every inline-code mention of a public export links to its entry (every mention, not only the first).
- Guides: every concept relied on links to its home in Learn.
- Reference: every entry links to at least one Learn heading.
- The link check: every internal link resolves to an existing page and every anchor to an existing heading.
- Record the list of published URLs (pages + anchors). A page that leaves the list needs a redirect; an anchor that leaves needs an alias on its new heading (fragments cannot be redirected). A deleted export redirects to its nearest parent page. Keep redirects and aliases for good.

## Style

- Simple, declarative sentences: short, one idea each, stated as fact. Use `GLOSSARY.md` terms exactly and in one sense everywhere.
- Selling belongs only to Learn's first section.
- Style review (what automation cannot judge): findings name the line and rule — hedged sentences or two ideas in one; term used outside its glossary sense or a synonym where a term exists; a restated fact that should link to its home; a skipped problem; a forward mention a better order would remove.

## Automated checks

If the project has docs tooling, each check runs in CI and fails on violation: (1) examples compile/type-check; (2) export/entry coverage both ways; (3) cross-links; (4) internal links/anchors; (5) redirects/aliases for removed URLs. The skill does not bundle scripts: use the project's own tooling, and report any check that could not be run.
