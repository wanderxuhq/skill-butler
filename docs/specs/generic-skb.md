# Generic skb CLI

## Problem Statement

`skb` is currently coupled to the skill-butler suite. It requires a repository root with `skills/` and `shared/`, hardcodes `ss` as the router skill, generates a `dist/` tree by copying shared rules and writing an `ss` catalog, and carries suite-specific scaffolding, inspection, routing, install, and data-path logic. A skill repository today is usually just Markdown files and scripts with no build step or suite layout. For any skill repository, only the universal parts are needed: discovering skills, validating them, and listing or showing their metadata. Everything else belongs to the suite or its own tooling.

## Solution

Make `skb` a small standalone CLI with three commands — `lint`, `list`, and `show` — that works in the current directory (or an explicit root), discovers skill directories, and operates on them in place. It has no config file and no knowledge of shared rules, routers, catalogs, `dist/`, builds, scaffolding, routing fixtures, or installation. `skb` is developed and released independently with prebuilt binaries.

skill-butler becomes a plain content repository that consumes released `skb` only during development and CI. Its skills are installed and used directly from source; shared rules are exposed through suite-owned relative symlinks; the `ss` catalog is a committed file; routing-fixture checking remains suite-owned tooling.

## User Stories

1. As a skill author, I want to run `skb` in any skill repository without a suite layout or config file, so that single-skill and multi-skill repositories both work.
2. As a skill author, I want `skb` to default to the current directory and accept an explicit root override, so that I can run it from anywhere.
3. As a skill author, I want discovery limited to a root `SKILL.md` and `skills/*/SKILL.md`, so that generated, vendored, or nested copies are not picked up accidentally.
4. As a skill author, I want a skill to be a directory with `SKILL.md` plus arbitrary references, scripts, and assets, operated on in place, so that I do not need a build output directory.
5. As a skill author, I want standard `name` and `description` frontmatter required, optional suite fields (`invocation`, `triggers`, `modes`, `version`, `status`) validated only when present, and triggers not required for model-invoked skills.
6. As a skill author, I want `skb lint` to validate frontmatter, names, modes, trigger conflicts, references, and orphan reference files without assuming a router, shared directory, or build step.
7. As a skill author, I want referenced files to be resolved as ordinary paths inside the skill directory, including symlinked files/directories, so that suite-owned shared links work without `skb` knowing about `shared`.
8. As a skill author, I want `skb list` to show every discovered skill with an `INVOCATION` column, including both model- and user-invoked skills and any router skill.
9. As a skill author scripting with shell, I want `skb list --tsv` to output full descriptions in stable tab-separated columns, so I can build a Markdown catalog with `awk`/`read` without `jq`.
10. As a script consumer, I want every command that supports `--json` to also support `--tsv`, with a fixed no-header schema and the same exit code, so that shell workflows never need a JSON parser.
11. As a skill author, I want `skb show` to display one skill's metadata and references in human, JSON, and TSV forms.
12. As a skill-butler maintainer, I want the suite to have no `dist/` directory or build step, so that source skill directories are directly installable.
13. As a skill-butler maintainer, I want shared rules to be exposed through suite-owned relative symlinks inside skill directories, and `skb` to treat them as ordinary files, so `shared` remains a content concern.
14. As a skill-butler maintainer, I want the `ss` catalog to be a committed Markdown file whose exclusion of `ss` and skill order are decided by `ss`, while `skb list --tsv` supplies raw rows.
15. As a skill-butler maintainer, I want routing-fixture checking and trigger matching to remain suite-owned tooling, so that `skb` carries no suite-specific routing logic.
16. As a skill-butler user, I want installation and linking to work directly from source skills without building or installing `skb`, so using the skill suite has no Rust or toolchain dependency.
17. As a skill-butler maintainer, I want installation, dev-linking, docs, and the `merge` skill updated to the new commands and source-skill layout, with no references to `dist/`, `skb new`, `skb route`, `skb build`, `skb doctor`, `skb targets`, or a bundled `skb` binary.
18. As a `skb` maintainer, I want `skb` in its own repository with independent versioning, CI, tests, and cross-platform prebuilt releases, so that any skill repository can install the same binary.
19. As a maintainer or contributor, I want tests at the public CLI boundary to enforce the TSV/JSON parity rule and every command contract, so future machine-readable outputs cannot drift apart.

## Implementation Decisions

- **Product boundary**: `skb` is a standalone Rust CLI in its own repository with an independent semantic version, CI, tests, and prebuilt release binaries for Linux (x64 and arm64). Keep it dependency-free where practical. skill-butler contains no `skb` source, no bundled binary, and no runtime dependency on `skb`; it pins a released version only for development and CI.
- **Working root and discovery**: default root is the current working directory; `--root <dir>` overrides it. Discover `<root>/SKILL.md` and `<root>/skills/*/SKILL.md` only; do not scan recursively. No requirement that a `shared/` directory exists. A root single-skill repository does not need its folder name to match the skill `name`; a skill under `skills/<dir>` must still match its frontmatter name.
- **Skill format**: keep the existing flat, single-line frontmatter subset (no multiline or nested YAML in this version). `name` and `description` are required. `invocation`, `triggers`, `modes`, `version`, and `status` are optional extensions, validated only when present. `invocation` defaults to `model`; triggers are optional even for model-invoked skills. Unknown keys remain warnings.
- **Lint behavior**: validate parsing, required fields, kebab-case names, name/directory agreement where applicable, optional field values, duplicate triggers within a skill, exact cross-skill trigger conflicts when triggers exist, declared modes having matching body entries, referenced files existing, and orphan files under `references/`. Reference resolution is ordinary local file resolution inside the skill directory (symlinks followed). There is no router-skill requirement and no special handling of `references/shared/...` or any shared directory.
- **Command set**: exactly `lint`, `list`, and `show` (plus global `--root`, help, and version). Removed suite concepts and commands: `new`, `inspect`, `route` and routing fixtures, `build`, `dist`, catalog generation, shared copying, router role, `targets`, install/symlink `doctor`, and config files. No command operates on Agent installation directories. Trigger matching and routing-fixture checking are suite-owned; external-skill overlap comparison is a `merge` workflow concern.
- **Command contracts**:
  - `skb lint [--strict] [--json] [--tsv]` keeps exit semantics; `--strict` fails on warnings. JSON keeps its summary/diagnostics object; TSV emits one row per diagnostic with columns `level`, `path`, `line`, `message`, and no rows when clean.
  - `skb list [--json] [--tsv]` lists all discovered skills (no invocation or router filtering). Human output columns are name, invocation, modes, description (description truncated for display). JSON keeps the full per-skill fields. TSV has no header and columns `name`, `invocation`, `modes`, `description` with the full description.
  - `skb show <name> [--json] [--tsv]` shows one skill and its references. TSV is one row with columns `dir`, `name`, `description`, `version`, `status`, `invocation`, `triggers`, `modes`, `path`, `references`.
- **TSV convention (binding)**: every command with `--json` also supports `--tsv`. UTF-8, no header, tab-separated, one record per line, arrays comma-joined, absent/empty values as empty fields, deterministic order, same exit code as the corresponding JSON/human mode.
- **skill-butler migration**: remove `dist/`, build output generation, bundled `skb` binary, and Rust tooling from the content repository. Source skill directories are directly installed/linked. Each skill that uses shared rules gets a relative `references/shared` symlink to the suite shared rules, maintained by the suite. The `ss` catalog is a committed Markdown file (`# ss catalog`, note, then `- **<name>** — <full description>` lines in ss-chosen order, excluding `ss`); `ss` owns filtering and order, optionally via a suite-local shell script consuming `skb list --tsv`. Routing fixtures stay in suite-owned test data with suite-owned checking. Installation and dev-link scripts own their target directory lists and symlink source skills directly, with no build step and no `skb` requirement. Docs, README, and the `merge` skill are updated to the reduced command set and source-skill layout.

## Testing Decisions

- Tests assert externally observable CLI behavior: stdout (human/JSON/TSV), stderr, and exit codes, using isolated temporary skill repositories. This matches the existing subprocess-style CLI tests; do not mock internal modules.
- Primary test seam: the built `skb` executable invoked against temporary roots covering single-skill root layout, multi-skill `skills/*` layout, explicit `--root`, non-recursive discovery, and discovery defaults in the current directory.
- Cover lint rules and diagnostics separately from formatting, including symlinked references resolving as ordinary files, missing references, orphans, optional fields present/absent, trigger conflicts, and mode declarations.
- Cover `--json`/`--tsv` parity for `lint`, `list`, and `show` with table-driven tests: column order, no header, comma-joined arrays, empty fields, full descriptions in list TSV, and identical exit codes.
- Cover `list` showing all skills with invocation values including user-invoked and router-like skills, `show` in human/JSON/TSV forms, and rejection of unknown commands such as `new` or `route`.
- In skill-butler, update the installer smoke test to prove install/upgrade/link behavior works directly from source skills with no `dist/` and no `skb`; verify the committed `ss` catalog structure; keep routing fixture checks in suite-owned tests.

## Out of Scope

- Config files of any format and custom discovery paths beyond `--root`.
- Recursive skill discovery, nested or multiline YAML frontmatter, and non-flat metadata formats.
- Scaffolding (`new`), trigger matching and fixture running (`route`), external-skill overlap scoring (`inspect`), build/dist/catalog/shared resolution, router roles, `targets`, and installation/linking commands.
- Network access, git URL inspection, registries, and publishing.
- LLM-based routing evaluation.
- Windows release binaries in the initial release.

## Further Notes

- Assumption: the existing flat frontmatter parser and reference-extraction rules remain sufficient for now; unsupported YAML is reported clearly rather than accepted.
- Assumption: `skb` keeps a small dependency footprint; no runtime JSON processing tooling is added because TSV covers shell use cases.
- Catalog automation and routing-fixture checks remain suite-owned content tooling; `skb` only provides generic `lint`, `list`, and `show`.
- Suggested delivery order: establish the generic CLI contracts and tests, migrate skill-butler content/install/docs off `dist` and `skb` internals, then move the tool to its independent repository/release pipeline. Exact ticket breakdown belongs to the tickets step.
