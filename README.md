# skill-butler

A personal Agent skill suite: 11 core skills (entry point `ss`). Every skill is Markdown and scripts, with no version-control assumptions.

## Installation

Requires `bash`.

```bash
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
```

One command downloads the repository archive, installs to `~/.local/share/skill-butler`, and symlinks the 11 skills into `~/.agents/skills` (plus existing `~/.claude/skills` and `~/.cursor/skills`). Source skill directories are linked directly; there is no build step and no bundled CLI.

Common options:

```bash
# Add or select an Agent skill directory (repeatable)
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash -s -- --target ~/.cursor/skills

# Back up and replace existing real directories or external symlinks at the target
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash -s -- --force

# With a downloaded install.sh, set the install directory or branch
bash install.sh --home ~/apps/skill-butler --ref main
bash install.sh --help

# Uninstall: remove suite-owned links and delete the install directory
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash -s -- --uninstall
bash install.sh --uninstall --home ~/apps/skill-butler --target ~/.cursor/skills
```

- Default install directory: `~/.local/share/skill-butler` (`--home` or `SKILL_BUTLER_HOME`); default branch: `main` (`--ref` or `SKILL_BUTLER_REF`).
- With `--force`, old directories are backed up under `<target>/.skill-butler-dev-backup/<timestamp>/`.
- Re-run the same command to upgrade; existing suite-owned symlinks (including legacy `dist/` links) are upgraded in place.
- `--uninstall` accepts `--home` and `--target`; it removes only symlinks pointing into the install directory and deletes it. Unrelated files, real directories, and `.skill-butler-dev-backup` backups are kept.
- Optional long-term routing preferences: `~/.config/skill-butler/rules.md` (one rule per line; `#` starts a comment).

Developing skills in a repository checkout (uses the current sources):

```bash
./scripts/dev-link.sh     # link this checkout's skills/ into Agent directories
./scripts/check-routing.sh
bash tests/install-smoke.sh
```

> Use either the installed copy (`~/.local/share/skill-butler`) or a checkout for a given Agent directory. When switching, pass `--force` to back up the old links.

## Usage

- The entry skill is `ss`. Ask the Agent to route with `ss`, or describe the task directly. It reads `skills/ss/references/catalog.md` and selects one lead skill. When a request has multiple independent deliverables or later stages, it adds supporting skills (at most 3 task skills total, plus `coding-baseline` as a baseline), executed in parallel or in order.
- Priority: explicit user request → project `AGENTS.md` / `CLAUDE.md` → `rules.md` → task skill (with `coding-baseline` stacked for coding/review work) → follow-up flow. Ask one question when candidates are unclear.
- You can also name a skill directly, for example `clarify`, `plan`, `implement`, or `review`.
- Replies follow the user's language.

## Skills

| Skill | Purpose | Modes |
|---|---|---|
| `ss` | Entry router | — |
| `coding-baseline` | Coding behavior baseline (smallest complete change, verifiable goals, surgical edits) | lite / full / ultra / off |
| `clarify` | Clarify requirements, design, or workflows before coding | interview (default) / docs / workflow |
| `plan` | Specs, tickets, decision maps, issue triage | spec (default) / tickets / wayfinder / triage |
| `implement` | Implement a task, spec, test-first work, or behavior-preserving refactor | task (default) / spec / test-first / refactor |
| `diagnose` | Evidence-first diagnosis of hard bugs and performance regressions | — |
| `review` | Review changes, whole-project quality, architecture deepening, or security | change (default) / senior / repo / architecture / security |
| `ship` | Prepare changes for delivery: pre-ship checks, change summaries, changelogs, release notes | — |
| `understand` | Understand, explain, or analyze codebase impact (prompt-only) | graph (default) / ask / explain / diff / domain / onboard |
| `merge` | Adopt an external skill into this suite without duplication (discuss classification, then apply) | propose (default) / apply |
| `docs` | Write, restructure, and verify project and Agent documentation | — |

Shared rules live in `shared/`: `coding-principles.md`, `testing.md`, `review-standards.md`, `deep-module-vocab.md`, `domain-modeling.md`. Skills reference them through suite-maintained relative symlinks at `references/shared/`.

Common flows (full list in `skills/ss/references/flows.md`):

| Scenario | Chain |
|---|---|
| Vague request to implementation | `clarify` → `plan` → `implement` → `review` |
| Small bug | `diagnose` → `implement` (test-first) → `review` |
| Unfamiliar codebase | `understand` → `plan` or `review` |
| Architecture / refactor review | `understand` → `review` (architecture) → `plan` → `implement` |
| Ship a finished change | `review` → `ship` |
| Adopt an external skill | `merge` (propose → discuss → confirm → apply → review) |
| Write or organize docs | `docs` |
| Change code and update docs | Lead skill (e.g. `implement`) + supporting skill (e.g. `docs`) |

## Development

Skill development uses the standalone `skb` CLI for validation and inspection; this repository contains no Rust tooling, no bundled binary, and no build output:

```bash
skb lint [--strict] [--json] [--tsv]    # validate discovered skills
skb list [--json] [--tsv]               # list all skills (including invocation column)
skb show <name> [--json] [--tsv]        # show one skill and its references
```

`skb` lives at `https://github.com/wanderxuhq/skb`; every `--json` command also supports `--tsv`. Run it from the project root; it discovers `skills/*/SKILL.md`.

- **Editing an existing skill**: edit `skills/` or `shared/`. Symlinks point directly at `skills/`, so changes take effect immediately. Each skill that references shared rules has a relative `references/shared` symlink to the suite `shared/` directory.
- **Catalog**: `skills/ss/references/catalog.md` is a maintained file, not generated by a tool. `ss` owns which skills are listed and their order; update it when skills are added, renamed, or their descriptions change. `skb list --tsv` provides the raw rows for shell conversion.
- **Routing fixtures**: `tests/routing-cases.tsv` maps sample prompts to the expected lead skill; `./scripts/check-routing.sh` checks them (static trigger matching, not a replacement for a live routing session).
- **Installer smoke test**: `bash tests/install-smoke.sh` exercises install, upgrade, legacy-link replacement, conflict refusal, `--force`, and `--uninstall` in a temporary `HOME`.
- **Single hand-written source of truth**: `skills/` and `shared/`. Do not add a `dist/` directory.
- **Adopting an external skill**: read the upstream skill directly, then follow the `merge` skill's `propose` flow to discuss classification and wait for confirmation before editing.

### Frontmatter

`skills/<name>/SKILL.md` uses a single-line frontmatter subset:

```yaml
---
name: my-skill                 # required, lowercase kebab-case, matches directory name
description: "..."             # required, one line
invocation: model              # optional: model (default) or user
triggers: [my skill, my trigger] # optional
modes: [fast, careful]         # optional, kebab-case; list each as `- **mode**` in SKILL.md
---
```

`version` and `status` are optional. Array items are comma-separated; `description` is capped at 1024 characters. `name` and `description` are the only required fields; triggers are optional.

## Directory Layout

```text
skill-butler/
├── install.sh                    # one-command installer (curl | bash)
├── tests/install-smoke.sh        # isolated installer/linker smoke test
├── tests/routing-cases.tsv       # routing fixture data
├── .github/workflows/            # CI workflow
├── skills/                       # 11 skill sources (the single hand-written source of truth)
│   └── ss/references/catalog.md  # catalog maintained by ss
├── shared/                       # rules shared across skills
├── scripts/dev-link.sh           # link this checkout's source skills into Agent directories
├── scripts/check-routing.sh      # suite-owned routing fixture check
├── docs/specs/                   # design specs
└── README.md
```

## Notes and Boundaries

- `./scripts/check-routing.sh` performs static trigger matching against the routing fixtures; skill quality and semantic routing are still validated in a live session.
- `skb lint` performs static checks (structure, references, exact trigger conflicts, mode entries).
- `merge`'s "discuss classification first, apply after confirmation" relies on the executing model following the skill instructions; the checker cannot enforce the conversation flow.
- `docs` automated checks (example compilation, export coverage, links/redirects) use the project's own documentation toolchain.
- `understand` is a lightweight prompt-only implementation; the upstream JS/Python graph engine, Figma API, and cloud publishing are outside its scope.
