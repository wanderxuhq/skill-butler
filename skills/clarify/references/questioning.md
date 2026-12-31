# Questioning guide

## The design tree

Treat the plan or design as a **design tree**: every decision branches into the decisions that hang off it. The **frontier** is every decision whose prerequisites are already settled — the questions you can ask now without guessing at answers you have not heard yet.

Work the tree in **rounds**:

1. Ask the whole current frontier in one round: number each question and attach your recommended answer. Word each so "yes" accepts the recommendation.
2. Wait for the user's answers. Do not answer the user's side yourself.
3. Settled answers push the frontier outward. Recompute the tree and ask the next round. A question that depends on something still open belongs to a later round, not this one.

Round format:

```text
❓ **Q1** — **<question title>**: <question body, may include choices>

➡️ <your recommended answer>

---

❓ **Q2** — **<question title>**: <question body>

➡️ <your recommended answer>
```

## Facts vs decisions

- Finding **facts** is your job, never the user's. When a frontier question needs a fact from the environment (files, commands, docs, tools), look it up — dispatch an explorer/sub-agent when it is large — and never ask the user for something you can check.
- **Decisions** belong to the user: put each on the frontier, give your recommendation, and wait.

## Good questions

- Prefer concrete choices over open-ended prompts.
- State why the question matters and give your recommendation so the user can say "yes".
- Cover edge cases, failure modes, scope boundaries, non-goals, and existing-code constraints.
- Surface assumptions instead of silently choosing. If two options genuinely tie, name both and the trade-off.
- Do not ask for facts you can look up in the codebase or environment.
- When the user answers, update your model and recompute what still needs asking; do not replay a script.

## Done

The session is done when the frontier is empty: every branch of the design tree visited, every fact looked up, nothing left silently assumed. Do not act on the plan until the user confirms you have reached a shared understanding.

Write a decision summary when done (settled decisions, deferred items, assumptions). In docs mode, also update the glossary and ADRs as decisions settle.
