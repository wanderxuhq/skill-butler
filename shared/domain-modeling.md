# Domain modeling

Use this when terminology, business rules, or hard-to-explain decisions matter.

- Build a glossary: one term per concept, short definition, example, and the invariants that always hold.
- Challenge fuzzy or overloaded words. Pick one name and use it in code, tests, docs, and conversation.
- Write down edge cases and counterexamples as scenarios; they become test cases and review checks.
- Record decisions that would be expensive to reverse in a short ADR: context, decision, alternatives, consequences.
- Keep glossary and ADRs close to the code they describe (or wherever the project already keeps them). Update them in the same change that changes the behaviour.
- Prefer concrete domain language over generic names like `data`, `item`, `manager`, `helper`.
