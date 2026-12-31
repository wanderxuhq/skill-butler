# skill-butler

A personal Agent skill suite: 10 core skills (entry point `ss`) plus the Rust development CLI `skb`. Every skill is Markdown; git tracks version history.

## Installation

Requires `bash`. The install script selects a working `skb` (building it from `tools/skb/` when needed).

```bash
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash
```

One command downloads the repository archive, installs to `~/.local/share/skill-butler`, builds `dist/`, symlinks the 10 skills into `~/.agents/skills` (plus existing `~/.claude/skills` and `~/.cursor/skills`), creates the `skb` CLI link at `~/.local/bin/skb`, and runs `skb doctor`.

Common options:

```bash
# Add or select an Agent skill directory (repeatable)
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash -s -- --target ~/.cursor/skills

# Back up and replace existing real directories or external symlinks at the target
curl -fsSL https://raw.githubusercontent.com/wanderxuhq/skill-butler/main/install.sh | bash -s -- --force

# With a downloaded install.sh, set the install directory or branch
bash install.sh --home ~/apps/skill-butler --ref main
bash install.sh --help
```

- Default install directory: `~/.local/share/skill-butler` (`--home` or `SKILL_BUTLER_HOME`); default branch: `main` (`--ref` or `SKILL_BUTLER_REF`).
- With `--force`, old directories are backed up under `<target>/.skill-butler-dev-backup/<timestamp>/`. If `~/.local/bin/skb` exists and is not a link owned by this suite, `--force` backs it up and replaces it.
- Re-run the same command to upgrade; existing symlinks at the same paths stay valid.
- Optional long-term routing preferences: `~/.config/skill-butler/rules.md` (one rule per line; `#` starts a comment).

Developing skills in a repository checkout (uses the current sources):

```bash
./scripts/dev-link.sh     # build and link this checkout's dist/ into Agent directories
./bin/skb doctor
```

> Use either the installed copy (`~/.local/share/skill-butler`) or a checkout for a given Agent directory. When switching, pass `--force` to back up the old links.

## Usage

- The entry skill is `ss`. Ask the Agent to route with `ss`, or describe the task directly. It reads `dist/skills/ss/references/catalog.md` and selects one lead skill. When a request has multiple independent deliverables or later stages, it adds supporting skills (at most 3 task skills total, plus `coding-baseline` as a baseline), executed in parallel or in order.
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
| `implement` | Implement a task, spec, or test-first work | task (default) / spec / test-first |
| `diagnose` | Evidence-first diagnosis of hard bugs and performance regressions | — |
| `review` | Review changes, whole-repo quality, or architecture deepening opportunities | change (default) / senior / repo / architecture |
| `understand` | Understand, explain, or analyze codebase impact (prompt-only) | graph (default) / ask / explain / diff / domain / onboard |
| `merge` | Adopt an external skill into this suite without duplication (discuss classification, then apply) | propose (default) / apply |
| `docs` | Write, restructure, and verify project and Agent documentation | — |

Shared rules live in `shared/`: `coding-principles.md`, `testing.md`, `review-standards.md`, `deep-module-vocab.md`, `domain-modeling.md`.

Common flows (full list in `skills/ss/references/flows.md`):

| Scenario | Chain |
|---|---|
| Vague request to implementation | `clarify` → `plan` → `implement` → `review` |
| Small bug | `diagnose` → `implement` (test-first) → `review` |
| Unfamiliar codebase | `understand` → `plan` or `review` |
| Architecture / refactor review | `understand` → `review` (architecture) → `plan` → `implement` |
| Adopt an external skill | `merge` (propose → discuss → confirm → apply → review) |
| Write or organize docs | `docs` |
| Change code and update docs | Lead skill (e.g. `implement`) + supporting skill (e.g. `docs`) |

## Development

Inside the repository use `./bin/skb`; the installed CLI is `skb`:

```bash
./bin/skb new my-skill --description "..." --trigger "my skill"    # create a skill
./bin/skb lint                                                      # validate structure, references, trigger conflicts
./bin/skb build                                                     # build dist/ and catalog
./bin/skb doctor                                                    # check dist and Agent-directory symlinks
./scripts/dev-link.sh                                               # sync symlinks after adding/removing a skill
```

| Command | Description |
|---|---|
| `skb lint [--strict] [--json]` | Static validation; `--strict` treats warnings as failures |
| `skb build [--check]` | Atomically writes `dist/`; `--check` reports drift and exits 1 |
| `skb list [--json]` / `skb show <name> [--json]` | List the suite / show one skill |
| `skb inspect <path or installed name> [--limit N]` | Read-only inspection of an external skill with overlap candidates (for `merge`) |
| `skb route <text>` | Show skills whose triggers statically match a prompt (routing check) |
| `skb targets` | Print default Agent skill directories (used by install/link scripts) |
| `skb doctor [--target DIR]... [--json]` | Lint + dist + symlink health check |

Global options: `--root <dir>`, `-h/--help`, `-V/--version`. Exit codes: `0` success, `1` validation/build/doctor failure, `2` usage error.

- **Editing an existing skill**: edit `skills/` or `shared/` → `./bin/skb lint && ./bin/skb build` (symlinks target `dist/`, so changes take effect immediately). `skb build` recursively copies referenced `shared/` files into `dist/skills/<name>/references/shared/`.
- **Routing fixtures**: `tools/skb/tests/routing-cases.tsv` maps sample prompts to the expected lead skill; `cargo test` checks them through `skb route` (static trigger matching, not a replacement for a live routing session).
- **Installer smoke test**: `bash tests/install-smoke.sh` exercises install, upgrade, stale-link cleanup, conflict refusal, and `--force` in a temporary `HOME`.
- **Switching platforms / changing `skb`**: the source is in `tools/skb/` with no third-party dependencies; run `cargo test --manifest-path tools/skb/Cargo.toml`, then rebuild and replace `bin/skb`.
- **Single hand-written source of truth**: `skills/` and `shared/`. `dist/` and `dist/skills/ss/references/catalog.md` are generated by `skb build`; do not edit them by hand.
- **Adopting an external skill**: run `skb inspect <path>` first, then follow the `merge` skill's `propose` flow to discuss classification and wait for confirmation before editing.

### Frontmatter

`skills/<name>/SKILL.md` uses a single-line frontmatter subset:

```yaml
---
name: my-skill                 # required, lowercase kebab-case, matches directory name
description: "..."             # required, one line
invocation: model              # optional: model (default) or user
triggers: [my skill, my trigger] # required and non-empty for model skills
modes: [fast, careful]         # optional, kebab-case; list each as `- **mode**` in SKILL.md
---
```

`version` and `status` are optional; `skb new` omits `version` by default. Array items are comma-separated; `description` is capped at 1024 characters.

## Directory Layout

```text
skill-butler/
├── install.sh              # one-command installer (curl | bash)
├── bin/skb                 # prebuilt Rust CLI
├── tools/skb/              # Rust source + cargo tests (incl. routing fixtures)
├── tests/install-smoke.sh  # isolated installer/linker smoke test
├── .github/workflows/      # CI: lint, build check, cargo test, installer smoke
├── skills/                 # 10 skill sources (the single hand-written source of truth)
├── shared/                 # rules shared across skills
├── scripts/dev-link.sh     # runs bin/skb build and links dist/ into Agent directories
├── dist/                   # skb build output (gitignored)
├── .cache/                 # temporary cache (gitignored)
└── README.md
```

## Notes and Boundaries

- `skb lint` performs static checks (structure, references, exact conflicts, mode entries); `skb route` checks static trigger matches against the routing fixtures; skill quality and semantic routing are still validated in a live session.
- `merge`'s "discuss classification first, apply after confirmation" relies on the executing model following the skill instructions; the checker cannot enforce the conversation flow.
- `docs` automated checks (example compilation, export coverage, links/redirects) use the project's own documentation toolchain.
- `understand` is a lightweight prompt-only implementation; the upstream JS/Python graph engine, Figma API, and cloud publishing are outside its scope.
