# Documentation for agents

Reference for any document an agent consumes: a skill, `AGENTS.md` / `CLAUDE.md`, or a document reached by a pointer. Packaging differs; the writing levers do not — the agent takes the same process every run, so wording decides when material is reached and how reliably.

## Context pointers

A **context pointer** names out-of-context material and encodes the condition for reaching it. A skill's description is one; a line in `AGENTS.md` naming a doc is the same object. The pointer's wording, not its target, decides retrieval. A must-have target behind a weakly worded pointer is a variance bug: sharpen the wording first; inline the material only if sharpening fails.

A pointer does two jobs: say what the material is, and list the **branches** that should trigger reaching it (a distinct case the document handles). Because every word of an always-loaded pointer costs, prune it harder than the body:

- **Front-load the leading word** — the pointer is where triggering happens.
- **One trigger per branch**; collapse synonyms that rename one branch.
- **Cut identity the body already carries.**

## The two loads

- **Context load**: always-loaded material (an `AGENTS.md` line, a skill description) spending tokens and attention every turn.
- **Cognitive load**: the human remembering which documents exist and when to reach for each; the human is the index. Spend it where human judgment matters; remove it where it does not.

Material reached only through a pointer escapes context load at the cost of the pointer's own line; material with no pointer rides entirely on cognitive load.

## Information hierarchy

Every document mixes **steps** (ordered actions the agent performs) and **reference** (definitions, rules, facts consulted on demand). Rank each piece:

1. **In-file step** — what the agent does, in order.
2. **In-file reference** — consulted on demand; a flat peer set of rules is legitimate.
3. **Disclosed reference** — in another file reached by a pointer, loaded only when it fires.

**Progressive disclosure** moves material down the ladder so the top stays legible. The cleanest disclosure test is branching: inline what every branch needs; push behind a pointer what only some branches reach. When steps exist, disclosed rules that interrupt them become a variance lever.

**Co-location**: keep a concept's definition, rules, and caveats beside each other under one heading so reading one part brings its neighbours. Scattering fragments one meaning; duplication repeats one meaning in two places. **Sprawl** — a document too long even when every line is live — is cured by the ladder: disclose reference behind pointers and split by branch or sequence.

## Steps and completion criteria

Every step ends on a **completion criterion**: the condition saying the work is done.

- **Clarity**: can the agent tell done from not-done? A vague bound invites **premature completion** — ending early while attention slips to later steps. Defend by sharpening the bound first (local and cheap); only if it is irreducibly fuzzy and you observe rushing, hide later steps by splitting across a real context boundary (hand-off or subagent dispatch; an inline call leaves later steps visible).
- **Demand**: how much the criterion requires ("every modified model accounted for" vs "produce a change list"). Demand drives legwork within the work; it binds flat reference too ("every rule applied").
- Strongest criteria are both checkable and exhaustive.

## When to split

Splitting spends one of the two loads; split only when the cut earns it.

- **By sequence**: split a run of steps when later steps tempt the agent to rush the current one. Do not merge sequences and expose later steps if that invites rushing.
- **By invocation** (skills): **model-invoked** keeps a description, fires autonomously and can be reached by other skills; the description is a permanent context pointer — write it model-facing with trigger branches. **user-invoked** only fires when the human names it; zero model context, but spends cognitive load. In this suite these are `invocation: model` (default) and `invocation: user`. Pick model-invocation only when the agent must reach the skill itself or another skill must call it.
- **Router skills**: when user-invoked skills pile up beyond memory, one router names the others and when to reach for each so there is one thing to remember. A router hints; it does not replace the target's own rules.

## Leading words

A **leading word** is a compact concept already in the model's pretraining that the agent thinks with while running the document (e.g. _tight loop_, _red_, _fog of war_, _tracer bullet_). Repeated as a token, never as a sentence, it accumulates a distributed definition and anchors a region of behavior in few tokens. Prefer an existing pretrained word; a coined word pays definition tokens what an existing word gives free.

It anchors twice: in the body, execution (the agent reaches for the same behavior whenever the word appears, and it focuses attention inside flat reference); in a pointer, invocation (shared language between prompts, docs, and codebase makes retrieval reliable). Refactor restated phrases into one leading word where possible.

**Negation** is the failure beside it: steering by prohibition drags the forbidden behavior into context. Prompt the positive target ("write one-line comments") so the banned behavior is never spoken. Keep a prohibition only as a hard guardrail that cannot be phrased positively, and pair it with the positive target.

## Pruning

- **Single source of truth**: one authoritative place per meaning, so behavior changes are one-place edits. Duplication costs maintenance and attention and inflates prominence.
- **The environment is a source of truth too** (`package.json` scripts, config, directory layout, `--help`). A document restating it is a **cache**; keep the cache only when lookup is expensive. Cache what cannot be looked up: unwritten conventions, reasons, gotchas.
- **Relevance**: does each line still bear on the document's job? Lines lose relevance by never bearing on the task or by going stale. Without pruning, **sediment** settles.
- **No-ops**: an instruction the model already obeys by default pays load to say nothing. The test is whether the line changes behavior versus the default. When a sentence fails, delete the whole sentence, not words from it. A leading word too weak to beat the default is also a no-op — pick a stronger word.
- **Positive phrasing**: state the target behavior; avoid prohibitions unless they are hard guardrails.

## Verify agent docs

- Every pointer's trigger branches are distinct and lead to material that actually exists.
- Every step has a completion criterion; no later step is exposed in a way that invites rushing.
- Every leading word is defined where needed and used consistently.
- No restated environment facts, duplicated rules, or no-op instructions remain.
