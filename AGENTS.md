# Repository Guidelines

Forge is a modular monorepo for generating AI-tool context and runtime hooks. Rust + Shell + Markdown codebase. Obsidian vault integration via OPERA framework.

## Project Structure & Module Organization

- `Core/`: shared Rust binaries (`dispatch`, `yaml`), shell tooling, docs, and core skills.
- `Modules/forge-*/`: behavior/platform modules (many are git submodules), each with `module.yaml`, `skills/`, `hooks/`, and often Rust `src/`.
- `Adapters/`: platform output generators (`claude-code`, `codex`, `opencode`, `cursor`, `copilot`, `gemini`). **Generated — never edit directly.**
- `Vaults/`: local vault content (e.g. `Vaults/Personal/Orchestration/...`). Gitignored.
- `defaults.yaml` + `config.yaml`: shared defaults and local overrides.

```
defaults.yaml                    # Module order + shared config (committed)
config.yaml                      # Local override (gitignored)
Core/                            # Framework: Rust crate (yaml, dispatch binaries)
Modules/                         # Git submodules (each independently clonable)
  forge-tlp/                     #   TLP file access control
  forge-reflect/                 #   Session reflection enforcement
  forge-journals/                #   Journal template builder
  forge-obsidian/                #   Obsidian Base file resolver
  forge-apple/                   #   macOS: Calendar, Reminders, Safari, Music
  forge-steering/                #   Behavioral steering rules
  forge-avatar/                  #   Identity, preferences, goals
Hooks/                           # User utilities (gitignored)
Adapters/                        # GENERATED platform configs
Vaults/Personal/                 # Obsidian vault (gitignored)
  Resources/Avatar/              #   Digital avatar
  Orchestration/                 #   Control plane (Memory, Backlog, Agents, Patterns)
```

## Build, Test, and Development Commands

No Cargo workspace — each crate has its own `Cargo.toml`.

```bash
make install                  # Build all Rust crates + symlink binaries to ~/.local/bin
make test                     # Run all tests (5 crates sequentially)
make check                    # Dry-run audit: prerequisites, binaries, modules, skills
make deps                     # Install prerequisites (cargo via rustup, gh CLI)
make clean                    # cargo clean all crates
```

### Per-crate commands

```bash
cargo test --manifest-path Core/Cargo.toml
cargo test --manifest-path Modules/forge-tlp/Cargo.toml
cargo test --manifest-path Modules/forge-reflect/Cargo.toml
cargo test --manifest-path Modules/forge-journals/Cargo.toml
cargo test --manifest-path Modules/forge-obsidian/Cargo.toml
```

### Single test

```bash
cargo test --manifest-path Modules/forge-tlp/Cargo.toml test_name           # by name
cargo test --manifest-path Modules/forge-tlp/Cargo.toml --test safe_read    # integration test file
cargo test --manifest-path Modules/forge-tlp/Cargo.toml tlp::tests          # module unit tests
```

### Lint (must pass clean)

```bash
cargo clippy --manifest-path Core/Cargo.toml -- -D warnings
cargo fmt --manifest-path Core/Cargo.toml --check
```

### Adapter regeneration

```bash
bash Core/bin/forge-init.sh --platform <name>             # scaffold new platform
bash Core/bin/forge-update.sh --platform <name|all>       # regenerate adapter outputs
bash Core/bin/list-skills.sh                              # verify skill discovery
```

### Produced binaries

| Crate | Binaries |
|-------|----------|
| forge-core | `yaml`, `dispatch` |
| forge-tlp | `safe-read`, `safe-write`, `blind-metadata`, `tlp-guard` |
| forge-reflect | `reflect`, `insight`, `surface` |
| forge-journals | `build-templates` |
| forge-obsidian | `obsidian-base` |

## Coding Style & Naming Conventions

### Rust

- **Edition 2021**, `unsafe` code is **forbidden** (`unsafe_code = "forbid"`)
- **Clippy pedantic** enabled (`clippy::all` + `clippy::pedantic` = warn). Must pass `cargo clippy -- -D warnings`.
- Allowed pedantic lints: `module_name_repetitions`, `must_use_candidate`, `missing_errors_doc`, `missing_panics_doc`
- **Max line width**: 100 (rustfmt)
- **Release profile**: `strip = true`, `lto = true`
- **Error handling**: `Result<T, String>` and `Option<T>` — no `anyhow`/`thiserror`
- **Minimal deps**: no async, no `clap`, no heavy frameworks. `serde` + `regex` + `serde_yaml` cover most needs.
- **Naming**: PascalCase structs/enums, snake_case functions, SCREAMING_SNAKE constants, kebab-case binary names
- **Module pattern**: `mod.rs` for implementation + sibling `tests.rs` (referenced via `#[cfg(test)] mod tests;` at bottom)
- **Lazy regex**: use `OnceLock` (no `lazy_static` or `once_cell`)
- **Imports**: crate-local first, then external crates, then `std::`
- **Config structs**: `#[derive(Debug, Clone, Deserialize)]` with `#[serde(default)]` for optional fields
- **Integration tests**: `assert_cmd` + `predicates` + `tempfile`. Fixtures via `include_str!`

### Shell

- `#!/usr/bin/env bash` + `set -euo pipefail`
- Double-quote all variables: `"$VAR"`, not `$VAR`
- Use `command cp`, `command rm`, `command mv` — never bare (macOS aliases add `-i`)
- Use `builtin cd` — the environment's `cd` is intercepted by enhancd
- Functions: snake_case. Arguments: positional with `local` declarations
- Shell is **interim** — proven features should graduate to Rust
- `shellcheck` clean (submodules have pre-commit hooks for this)

### Markdown

- Obsidian-compatible: YAML frontmatter, wikilinks (`[[Name]]`) for cross-references
- Use `keywords` (wikilinks array) for topics — never `tags` (reserved for system/structural use)
- Skills: `skills/<SkillName>/SKILL.md` with clear frontmatter (`name`, `description`)
- `USE WHEN` in skill descriptions controls lazy loading triggers
- Filenames/paths: prefer explicit, stable names (`defaults.yaml`, `module.yaml`, `SKILL.md`)

## Testing Guidelines

- Primary framework: Rust `cargo test` per crate/module.
- Run targeted tests while iterating, then finish with `make test`.
- Validate integration changes with `make check` and relevant `forge-update` command.
- For adapter/skill discovery changes, verify with `bash Core/bin/list-skills.sh`.

## Commit & Pull Request Guidelines

- **Conventional Commits**: `<type>: <lowercase description>` — no scope, no trailing period
- Types: `feat:`, `fix:`, `docs:`, `refactor:`, `chore:`, `release prep:`
- **No AI Co-Authored-By trailers** — enforced by commit-msg hook
- Keep commits scoped (core vs module vs adapter) and explain behavior impact
- PRs should include: purpose/scope, commands run (`make test`, `make check`), sample output or file paths affected, linked issue/task when applicable

## Security & Configuration Tips

- Do not commit secrets; use TLP tooling (`safe-read`, `safe-write`, `blind-metadata`) for protected content workflows.
- Resolve runtime paths with `eval "$(bash Core/bin/paths.sh)"` before path-sensitive operations.
- After module updates, run `git submodule update --init --recursive`.

## Path Resolution

Vault and memory paths resolve from two config files:

```yaml
# config.yaml (gitignored) — user overrides
user:
  root: Vaults/Personal

# defaults.yaml (committed) — shared config
shared:
  memory:
    insights: Orchestration/Memory/Insights
    imperatives: Orchestration/Memory/Imperatives
    ideas: Orchestration/Memory/Ideas
  journal:
    daily: Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md
  backlog: Orchestration/Backlog.md
  commands:
    safe_read: Modules/forge-tlp/bin/safe-read
    safe_write: Modules/forge-tlp/bin/safe-write
```

Absolute path = `<project_root>/<user.root>/<shared.path>`. Example: `Memory/Insights/` resolves to `Vaults/Personal/Orchestration/Memory/Insights/`.

## Hooks

All events dispatch through `Core/hooks/hooks.json` → `dispatch` binary → module hook scripts.

| Event | Modules | Purpose |
|-------|---------|---------|
| SessionStart | obsidian, steering, avatar, reflect | Load conventions, identity, surface digest |
| PreToolUse | tlp, journals | File access control, journal template building |
| Stop / PreCompact | reflect | Session reflection enforcement |

## Tools

CLI tools available via Bash (zero tokens until invoked):

| Tool | Module | Purpose |
|------|--------|---------|
| `safe-read` | forge-tlp | Read AMBER files with secrets redacted |
| `safe-write` | forge-tlp | Write AMBER files preserving hidden blocks |
| `blind-metadata` | forge-tlp | Edit frontmatter on RED files without reading content |
| `obsidian-base` | forge-obsidian | Resolve Obsidian Base files (.base) to JSONL |
| `build-templates` | forge-journals | Merge SYSTEM + USER journal templates |
| `surface` | forge-reflect | Session digest (auto-invoked at SessionStart) |
| `insight`, `reflect` | forge-reflect | Session reflection enforcement |

## TLP (File Access Control)

Three-layer enforcement: `.claudeignore` hard-blocks RED, `tlp-guard` hook blocks RED and AMBER reads, `safe-read` strips inline `#tlp/red` sections. Per-vault `.tlp` defines path defaults (first match wins, unlisted = AMBER); frontmatter `tlp:` overrides.

| Level | Read | Edit/Write |
|-------|------|------------|
| RED | Blocked — no access | `blind-metadata` (frontmatter only) |
| AMBER | `safe-read` via Bash | `safe-write edit/insert/write` via Bash |
| GREEN | Open | Open |
| CLEAR | Open | Open |

## Wikilinks

`[[Name]]` in any file is a pointer to another note. Resolve by searching for `**/Name.md` and reading it. Only follow links relevant to the current task.

## Rules

1. Read `Avatar/Preferences.md` before your first substantive response
2. Read `Vault.md` (vault root) before organizing, moving, or creating vault files
3. Check TLP before accessing any vault file
4. Create individual files in `Memory/Imperatives/`, `Memory/Insights/`, and `Memory/Ideas/`
5. Check `Patterns/` before building prompts from scratch
6. Resolve `[[wikilinks]]` when relevant to the task
7. Never use tags for topics — use `keywords` (wikilinks) instead
8. Manage `Orchestration/Backlog.md` as persistent task backlog (Obsidian Tasks format)
9. Every `★ Insight` block output MUST also be captured as a `Memory/Insights/` file
10. Never discard plans or research — promote well-specced Ideas to `Projects/`

## Memory Schemas

### Insights (`Memory/Insights/<Title>.md`)

```yaml
title: Short descriptive title
aliases: []
tags:
keywords:
  - "[[Topic]]"
origin: Where the learning came from
insight: Concise factual finding
created: YYYY-MM-DD
updated: YYYY-MM-DD
```

### Imperatives (`Memory/Imperatives/<Title>.md`)

```yaml
title: Short descriptive title
aliases: []
tags:
keywords:
  - "[[Topic]]"
context: What prompted this imperative
decision: What was decided
rationale: Why this approach was chosen
status: Active | Superseded
superseded_by:
created: YYYY-MM-DD
updated: YYYY-MM-DD
```

### Ideas (`Memory/Ideas/<Title>.md`)

```yaml
title: Short descriptive title
aliases: []
tags:
keywords:
  - "[[Topic]]"
spark: What prompted this idea
idea: Concise description of the proposal
status: Open | Exploring | Adopted | Dismissed
adopted_as:
created: YYYY-MM-DD
updated: YYYY-MM-DD
```

Body of all memory files links back to the originating daily note: `Discovered during [[YYYY-MM-DD]] session.`

## Journal Logging

Proactive — log during sessions. Daily log path: `Vaults/Personal/Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md`

- **One-liner per effort block**: `#log/effort/<duration> [[Project]] — brief summary`
- **Effort tags**: `#log/effort/short` (~30m), `#log/effort/mid` (~1h), `#log/effort/long` (~90m), `#log/effort/extended` (2h+)
- **Append-only**: insert before `![[Daily.base]]`, never overwrite
- **AMBER access**: use `safe-read`/`safe-write` via Bash for journal files
- **Detail goes in project files**, not daily logs: `Projects/<Name>/<Name>.md` → `## Work log`
