# Repository Guidelines

Forge is a modular monorepo for generating AI-tool context and runtime hooks. Rust + Shell + Markdown codebase. Obsidian vault integration via OPERA framework.

## Project Structure

- `Modules/forge-core/` — Rust crate (`yaml`, `dispatch` binaries), shell tooling, core skills
- `Modules/forge-*/` — git submodules: `forge-tlp`, `forge-reflect`, `forge-journals`, `forge-obsidian`, `forge-apple`, `forge-steering`, `forge-avatar`
- `Adapters/` — **generated** platform configs (claude-code, cursor, copilot, etc.) — never edit directly
- `defaults.yaml` — module order + shared config (committed); `config.yaml` — local override (gitignored)
- After module updates: `git submodule update --init --recursive`

## Build, Test, and Development Commands

No Cargo workspace — each crate has its own `Cargo.toml`.

### Make targets

```bash
make install                  # Build all Rust crates + symlink binaries to ~/.local/bin
make test                     # Run all tests (5 crates sequentially)
make check                    # Dry-run audit: prerequisites, binaries, modules, skills
make deps                     # Install prerequisites (cargo via rustup, gh CLI)
make clean                    # cargo clean all crates
```

### Per-crate commands

```bash
cargo test --manifest-path Modules/forge-core/Cargo.toml
cargo test --manifest-path Modules/forge-tlp/Cargo.toml
cargo test --manifest-path Modules/forge-reflect/Cargo.toml
cargo test --manifest-path Modules/forge-journals/Cargo.toml
cargo test --manifest-path Modules/forge-obsidian/Cargo.toml
```

### Single test

```bash
cargo test --manifest-path Modules/forge-tlp/Cargo.toml -- test_name        # by name substring
cargo test --manifest-path Modules/forge-tlp/Cargo.toml --test safe_read    # integration test file
cargo test --manifest-path Modules/forge-tlp/Cargo.toml -- tlp::tests       # module unit tests
```

### Lint (must pass clean)

```bash
cargo clippy --manifest-path Modules/forge-core/Cargo.toml -- -D warnings
cargo fmt --manifest-path Modules/forge-core/Cargo.toml --check
```

Run both for every crate you modify. Clippy with `-D warnings` is enforced — pedantic warnings are errors.

### Adapter regeneration

```bash
bash Modules/forge-core/bin/forge-update.sh --platform <name|all>   # regenerate adapter outputs
bash Modules/forge-core/bin/forge-init.sh --platform <name>          # scaffold new platform
bash Modules/forge-core/bin/list-skills.sh                           # verify skill discovery
```

## Rust Coding Style

### Compiler & Lint Settings

- **Edition**: 2021. `unsafe_code = "forbid"` in every crate.
- **Clippy pedantic** enabled (`clippy::all` + `clippy::pedantic` = warn, `-D warnings` enforced)
- Allowed pedantic lints: `module_name_repetitions`, `must_use_candidate`, `missing_errors_doc`, `missing_panics_doc`
- **Max line width**: 100 (rustfmt default)
- **Release profile**: `strip = true`, `lto = true`

### Error Handling

- Use `Result<T, String>` and `Option<T>` — no `anyhow`, no `thiserror`
- Format errors inline: `Err(format!("could not parse: {path}"))`
- Binaries return `ExitCode` from `main()`, print errors to stderr via `eprintln!()`
- Use `let-else` for early returns: `let Ok(val) = expr else { return ...; };`

### Dependencies

Minimal. Core deps: `serde` + `serde_yaml` + `regex`. No async, no heavy frameworks.
`clap` is allowed only in `forge-reflect` (documented exception). New crates should avoid it.

### Naming Conventions

| Kind | Style | Example |
|------|-------|---------|
| Structs, Enums | PascalCase | `Classification`, `ForgeConfig` |
| Functions, methods | snake_case | `classify_file`, `redact_tlp_sections` |
| Constants | SCREAMING_SNAKE | `TLP_RED_MARKER`, `SECRET_PATTERNS` |
| Binary names | kebab-case | `safe-read`, `blind-metadata` |

### Import Ordering

Crate-local first, then external crates, then `std::`:

```rust
use crate::redact;
use crate::tlp;

use regex::Regex;
use serde::Deserialize;

use std::fs;
use std::path::Path;
use std::sync::OnceLock;
```

### Module Pattern

- `mod.rs` for implementation, sibling `tests.rs` for unit tests
- Reference at bottom of `mod.rs`: `#[cfg(test)] mod tests;`
- Binaries (`src/bin/*.rs`) use inline `#[cfg(test)] mod tests { ... }` instead
- Library roots (`lib.rs`) are pure re-exports, no inline tests

### Lazy Regex

Use `std::sync::OnceLock` — no `lazy_static` or `once_cell`:

```rust
fn secret_regex() -> &'static Regex {
    static RE: OnceLock<Regex> = OnceLock::new();
    RE.get_or_init(|| Regex::new(PATTERN).expect("regex must compile"))
}
```

### Config Structs & Integration Tests

- Config: `#[derive(Debug, Clone, Deserialize)]` with `#[serde(default)]`. Shared fields wired through `apply_shared()`.
- Integration: `assert_cmd` + `predicates` + `tempfile`. Fixtures via `include_str!`. Pattern: `tempdir()` → write fixtures → `Command::cargo_bin("name")` → assert.

## Shell Coding Style

- `#!/usr/bin/env bash` + `set -euo pipefail`
- **Quote all variables**: `"$VAR"`, never bare `$VAR`
- **Bypass aliases**: `command cp`, `command rm`, `command mv`, `command cd` — never bare (aliases may intercept)
- Functions: `snake_case`, positional args with `local` declarations
- Must pass `shellcheck -S warning` (submodule pre-commit hooks enforce this)
- Shell is interim — proven features should graduate to Rust

## Markdown Conventions

- Obsidian-compatible: YAML frontmatter, wikilinks (`[[Name]]`) for cross-references
- Use `keywords` (wikilinks array) for topics — never `tags` (reserved for system/structural use)
- Skills: `skills/<SkillName>/SKILL.md` with frontmatter (`name`, `description`)

## Testing Workflow

1. Run targeted tests while iterating: `cargo test --manifest-path <path> -- <name>`
2. Run full crate tests: `cargo test --manifest-path <path>`
3. Finish with `make test` to verify all crates pass
4. For adapter/skill changes: `make check` + `bash Modules/forge-core/bin/list-skills.sh`

## Commit Guidelines

- **Conventional Commits**: `<type>: <lowercase description>` — no scope, no trailing period
- Types: `feat:`, `fix:`, `docs:`, `refactor:`, `chore:`, `release prep:`
- **No AI Co-Authored-By trailers** — enforced by commit-msg hook (strips Anthropic/OpenAI/Copilot/Cursor patterns)
- Keep commits scoped: core vs module vs adapter; do not commit secrets
