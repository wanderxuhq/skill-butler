# Classification guide

Use this as discussion material with the user, not an automatic decision table. Present the closest candidates and let the user choose.

## Compare on five dimensions

1. **Deliverable** — what artifact or decision the skill produces.
2. **Trigger moment** — when the user reaches for it; the intent behind the request.
3. **Process** — the steps or loop it runs.
4. **Completion criteria** — what "done" means.
5. **Dependencies** — scripts, tools, external services, assets.

## Options

| Option | When it fits | What changes |
|---|---|---|
| `duplicate` | Same deliverable, trigger moment, and completion as an existing skill | No new skill. Port only missing concrete rules or edge cases into that skill's `references/` or `shared/` |
| `extend existing` | Same deliverable and owner, but the source adds triggers, rules, or edge cases that belong in the existing skill | Update that skill's description, triggers, or references; no new mode |
| `mode of existing` | Same responsibility or stage, but a different output shape or process (for example `plan`'s spec vs tickets, or `implement`'s test-first loop) | Add a mode to that skill's `SKILL.md` (`modes`) and details under `references/` |
| `shared rule` | A cross-cutting principle or rule rather than a task skill | Add to `shared/` and reference it from the skills that need it |
| `new skill` | Different deliverable and independent completion criteria; folding it into any existing skill would make that skill unfocused | Create `skills/<name>/SKILL.md` and state why it cannot be a mode |
| `reference only` / `reject` | No new capability worth maintaining, external-service dependence, low quality, or merely a reference | Do not add to `skills/`; report why |

## Suite-fit rules

- **Start from the deliverable.** If the source changes how an existing job is done but produces no distinct artifact or decision with its own completion criteria, it is not a new skill. Fold it into the skill that owns that job as a mode or into `shared/` as a rule. Example: test-first TDD is a mode of `implement` plus rules in `shared/testing.md`, not a standalone `tdd` skill.
- **Cross-cutting principles go to `shared/`.** Vocabulary, review standards, coding principles, testing rules, and domain modeling are referenced by several skills; they do not become standalone skills.
- **Default to keeping the suite small.** One-off setup or configuration skills, CLI tools, visualization-only skills, pure writing workflows, and user rituals with no distinct task deliverable default to `reference only` or `reject` unless the user explicitly wants them in scope.
- **No application dependencies.** This suite is pure Markdown instructions. Do not add packages, binaries, or companion applications, and do not accept a source that requires a specific app/CLI; if a workflow can use an optional project tool, require a local/file-based fallback or leave it as `reference only` / `reject`.
- **A new skill must clear a high bar.** It needs a distinct deliverable, independent completion criteria, expected reuse, and a clear answer to "why can't this be a mode of an existing skill without making that skill unfocused?" Its triggers must be its own.
- **One owner per trigger branch.**
- **Don't refactor existing skills in an incoming merge** unless the user asks; report overlaps you notice instead.

## How to discuss

- Use `clarify` in **interview** mode (design-tree frontier rounds). When several decisions share context, ask the whole current frontier in one round: numbered questions with recommended answers, then wait; settled answers unlock the next round. For one decision, ask one question with a recommendation.
- Finding facts is your job (read the files, tools, environment; use an explorer/sub-agent for large lookups). Decisions belong to the user.
- Never decide `duplicate` or `mode` just because the responsibilities sound similar; the user confirms.
- If two options remain plausible, name both, give the trade-off (files added, trigger overlap, maintenance cost), and recommend one.
- Always surface new trigger phrases, any script or dependency, and what would be dropped from the upstream skill.

## Guardrails

- Prefer the option that adds fewer files and fewer trigger phrases, unless the user prefers otherwise.
- Keep one owner per trigger branch. If a new trigger would steal prompts from another skill, resolve that in the discussion before editing.
- A new skill is justified only by a distinct deliverable and completion criteria, not by length or by coming from a different author.
