# Classification guide

Use this as discussion material with the user, not as an automatic decision table. Present the closest candidates and let the user choose.

## Compare on five dimensions

1. **Deliverable** — what artifact or decision the skill produces.
2. **Trigger moment** — when the user reaches for it; the intent behind the request.
3. **Process** — the steps or loop it runs.
4. **Completion criteria** — what "done" means.
5. **Dependencies** — scripts, tools, external services, assets.

## Options

| Option | When it fits | What changes |
|---|---|---|
| `duplicate` | Same deliverable, trigger moment, and completion as an existing skill | No new skill. Port only missing concrete rules or edge cases into that skill's `references/` or `shared/`; keep the upstream name as an alias |
| `extend existing` | Same deliverable and owner, but the source adds triggers, rules, or edge cases that belong in the existing skill | Update that skill's description, triggers, or references; no new mode |
| `mode of existing` | Same responsibility or stage, but a different output shape or process (for example interview vs docs) | Add a mode to that skill's `SKILL.md` (`modes`) and details under `references/` |
| `shared rule` | A cross-cutting principle or rule rather than a task skill | Add to `shared/` and reference it from the skills that need it |
| `new skill` | Different deliverable and independent completion criteria; folding it into any existing skill would make that skill unfocused | Create `skills/<name>/SKILL.md` and state why it cannot be a mode |
| `reference only` / `reject` | No new capability worth maintaining, external-service dependence, low quality, or merely a reference | Do not add to `skills/`; report why |

## Discussion prompts

- "It overlaps with `<skill>` because both produce `<deliverable>`; the difference is `<trigger/process>`. I recommend `<option>` because `<reason>`. Do you want `<option>` or `<alternative>`?"
- If two options remain plausible, name both, give the trade-off (files added, trigger overlap, maintenance cost), and recommend one.
- Never decide `duplicate` or `mode` just because the responsibilities sound similar; the user confirms.
- Always surface new trigger phrases, the alias to keep, any script or dependency, and what would be dropped from the upstream skill.

## Guardrails

- Prefer the option that adds fewer files and fewer trigger phrases, unless the user prefers otherwise.
- Keep one owner per trigger branch. If a new trigger would steal prompts from another skill, resolve that in the discussion before editing.
- A new skill is justified only by a distinct deliverable and completion criteria, not by length or by coming from a different author.
- Do not refactor existing skills as part of an incoming merge unless the user asks; report existing overlaps instead.
