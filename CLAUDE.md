# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

Personal AI ecosystem. Markdown-based, two Obsidian vaults, modular plugins. OPERA framework (Orchestration, Projects, Environments, Resources, Archives).

## Shell

This environment has shell aliases that add interactive flags (`-i`) to common commands (`cp`, `mv`, `rm`) and intercept `cd` with `__enhancd::cd`. These break non-interactive Bash tool calls. **Always bypass aliases:**

| Instead of | Use | Why |
|-----------|-----|-----|
| `cd DIR` | `builtin cd DIR` or absolute paths | `cd` is intercepted by enhancd |
| `cp SRC DST` | `command cp SRC DST` | `cp` is aliased to `cp -i` |
| `mv SRC DST` | `command mv SRC DST` | `mv` is aliased to `mv -i` |
| `rm FILE` | `command rm FILE` | `rm` may be aliased to `rm -i` |

`command` bypasses all aliases and shell functions. `builtin` bypasses aliases and functions but only works for shell builtins (`cd`, `echo`, etc.). Prefer `command` for external programs and `builtin` for builtins.

## Structure

Key directories — see [Architecture](Core/docs/Architecture.md) for the full tree:

```
defaults.yaml                          # Module order + shared config (committed)
config.yaml                            # Local override — user.root, module list (gitignored)
Core/                                  # Framework (Rust crate: yaml + dispatch binaries)
  hooks/hooks.json                     # Single entry point — all events → dispatch binary
  skills/                              # Core skills: /Init, /Update, /Skills
Modules/                               # Git submodules (each independently clonable)
Hooks/                                 # User utilities — gitignored
Adapters/                              # GENERATED platform configs — never edit directly
  claude-code/CLAUDE.md                # generated for end-users (distinct from this project-root file)
Scratch/                               # Ephemeral workspace — gitignored
Vaults/Personal/                       # Main Obsidian vault (OPERA) — gitignored
  Resources/Avatar/                    # Digital avatar (Identity, Preferences, Goals, Beliefs, etc.)
  Orchestration/                       # Control plane (Agents, Patterns, Memory, Steering, Backlog)
```

## Wikilinks

`[[Name]]` in any file is a pointer to another note. Resolve by searching for `**/Name.md` and reading it. Only follow links relevant to the current task.

## TLP

Three-layer enforcement: `.claudeignore` hard-blocks RED, `tlp-guard` hook blocks RED and AMBER reads, `safe-read` binary strips inline `#tlp/red` sections. Per-vault `.tlp` defines path defaults (first match wins, unlisted = AMBER); frontmatter `tlp:` overrides.

| Level | Read | Edit/Write |
|-------|------|------------|
| RED | Blocked — no access | `blind-metadata` (frontmatter only) |
| AMBER | `safe-read` via Bash | `safe-write edit`, `safe-write insert`, or `safe-write write` via Bash |
| GREEN | Open | Open |
| CLEAR | Open | Open |

## Tools

CLI tools available via Bash (zero tokens until invoked, prefer over MCP). Module-specific tools are documented in each module's README.

| Tool | Module | Purpose |
|------|--------|---------|
| `safe-read` | forge-tlp | Read AMBER files with `#tlp/red` sections stripped and secrets redacted |
| `safe-write` | forge-tlp | Write/edit/insert AMBER files preserving hidden `#tlp/red` blocks and secrets |
| `blind-metadata` | forge-tlp | Edit frontmatter on RED files without reading content |
| `obsidian-base` | forge-obsidian | Resolve Obsidian Base files (.base) to JSONL |
| `build-templates` | forge-journals | Merge SYSTEM + USER journal templates |
| `surface` | forge-reflect | Session digest (auto-invoked at SessionStart) |
| `insight`, `reflect` | forge-reflect | Session reflection enforcement (auto-invoked at Stop) |

Personal tools (not committed): See `TOOLS.md` (gitignored) for local tool catalog including ekctl, himalaya, m365, and other user-specific utilities.

## Dependencies

Run `make deps && make install` to build all binaries and symlink to `~/.local/bin`. See [README](README.md) for full build commands and [CONTRIBUTING](CONTRIBUTING.md) for testing.

### Forge Modules (Rust, built by `make install`)

| Module | Binaries | Purpose |
|--------|----------|---------|
| `forge-core` | `yaml`, `dispatch` | YAML CLI + hook dispatcher (includes `audit` module for safety-net log parsing) |
| `forge-tlp` | `safe-read`, `safe-write`, `blind-metadata`, `tlp-guard` | TLP file access control |
| `forge-reflect` | `insight`, `reflect`, `surface` | Session reflection enforcement |
| `forge-journals` | `build-templates` | SYSTEM/USER template merging with data-driven transform rules |
| `forge-obsidian` | `obsidian-base` | Obsidian Base file resolver |

### Forge Modules (shell/skills only)

| Module | Purpose |
|--------|---------|
| `forge-apple` | macOS platform — Safari, Calendar, Reminders via ekctl |
| `forge-images` | Image processing — RasterToVector skill |
| `forge-council` | Multi-agent council orchestration |

## Build & Test

```bash
make install                  # build all, symlink to ~/.local/bin
make test                     # all Rust tests
make lint                     # cargo fmt --check + clippy (all crates) + shellcheck + semgrep OWASP
make security                 # semgrep OWASP + trufflehog secret scan
make check                    # dry-run audit (prerequisites, binaries, modules, skills)
make templates                # rebuild journal templates (after forge-journals changes)
make uninstall                # remove symlinks from ~/.local/bin
make clean                    # remove all build artifacts
```

Individual module tests:

```bash
cargo test --manifest-path Core/Cargo.toml                     # yaml, dispatch, project
cargo test --manifest-path Modules/forge-tlp/Cargo.toml        # safe_read, tlp_guard, blind_metadata
cargo test --manifest-path Modules/forge-journals/Cargo.toml   # build-templates
cargo test --manifest-path Modules/forge-reflect/Cargo.toml    # config, surface, transcript, prompt
cargo test --manifest-path Modules/forge-obsidian/Cargo.toml   # obsidian-base
```

Run a single test: `cargo test --manifest-path <path> -- <test_name>`

Code quality: `cargo fmt --manifest-path <path>` + `cargo clippy --manifest-path <path>`. Shell: `set -euo pipefail`, quote variables, `command` prefix for aliased commands (see Shell section).

### Adapter Regeneration

Adapters in `Adapters/` are generated — never edit directly. Source of truth: `Orchestration/` (and `Resources/Avatar/` if forge-avatar is installed).

```bash
bash Core/bin/forge-update.sh                     # regenerate current platform
bash Core/bin/forge-update.sh --platform all       # all platforms (claude-code, cursor, copilot, opencode, codex)
bash Core/bin/forge-update.sh --platform opencode  # specific platform
```

Agent sync: `Hooks/sync-agents.sh` deploys Obsidian agents to `~/.claude/agents/` (reads `claude.name`, `claude.model`, `claude.description`, `claude.tools` from frontmatter).

### Cross-Platform Env

Use `eval "$(bash Core/bin/paths.sh)"` to resolve Forge paths (`FORGE_ROOT`, `FORGE_USER_ROOT`, `SAFE_READ_CMD`, `SAFE_WRITE_CMD`, `JOURNAL_DAILY_PATH`, `BACKLOG_PATH`, memory dirs) consistently across Claude Code, Codex, OpenCode, and standalone shell.

## Three-Layer Architecture

Modules and vault content separate three concerns (following [PAI](https://github.com/danielmiessler/Personal_AI_Infrastructure)'s model):

| Layer | Source | What it provides |
|-------|--------|-----------------|
| **Identity** | `forge-avatar` | Who the user is — goals, preferences, digital avatar, self-knowledge (beliefs, strategies, models, faultlines, frames) |
| **Behaviour** | All modules | How the AI should behave — steering rules (forge-steering), access control (forge-tlp), vault conventions (forge-obsidian), journal conventions (forge-journals), reflection enforcement (forge-reflect) |
| **Knowledge** | Vault content + skills | What the AI knows — Memory/Insights/, Memory/Imperatives/, Memory/Ideas/, Patterns/, and operational skills (/Log, /DailyPlan, etc.) |

Identity tells the AI who it's working with. Behaviour modules enforce rules and conventions. Knowledge is accumulated experience and operational capabilities. Don't mix them — rules go in modules, knowledge goes in the vault.

## Module Hooks

`Core/hooks/hooks.json` is the **single entry point** — Claude Code routes all events to the `dispatch` binary, which reads `defaults.yaml` (or `config.yaml` override) and runs each module's hook scripts in order. Module-level `hooks.json` files exist for standalone plugin use (when a module is installed independently, not via forge-core).

Dispatch passes env vars (`FORGE_ROOT`, `FORGE_MODULE_ROOT`, `FORGE_LIB`, `FORGE_USER_ROOT`) and pipes Claude Code's JSON payload to each module's `hooks/<event>.sh`. Output modes: **concatenate** (SessionStart, PreCompact), **gate** (PreToolUse, Stop — exit 2 blocks), **passive** (PostToolUse, SessionEnd — output discarded).

### Hook dispatch table

Forge-core dispatches hooks to modules in `defaults.yaml` order:

| Module | Event | Trigger |
|--------|-------|---------|
| `forge-obsidian` | SessionStart | Vault conventions (wikilinks, tags, vault operations) |
| `forge-steering` | SessionStart | AI Steering Rules (Statement/Bad/Correct behavioural guardrails) |
| `forge-avatar` | SessionStart | Identity context (preferences, goals, digital avatar) |
| `forge-tlp` | PreToolUse (Read\|Edit\|Write) | File access control (blocks RED/AMBER reads) |
| `forge-journals` | PreToolUse (Skill) | Journal conventions (backlog, effort logging, templates) |
| `forge-reflect` | SessionStart, Stop, PreCompact | Surface digest (daily briefing data + Hook.md instruction), reflection enforcement |

See [Architecture.md](Core/docs/Architecture.md) for dispatch flow diagram, 3-tier event check, Hook.md convention, and DCI (Dynamic Context Injection) details.

## Shared Configuration

`defaults.yaml`'s `shared:` section is the single source of truth for vault topology paths used by multiple modules (journal location, backlog, memory directories, safe-read command). Without it, each module would hardcode the same paths independently.

```yaml
# defaults.yaml
shared:
  commands:
    safe_read: Modules/forge-tlp/bin/safe-read
  journal:
    daily: Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md
  backlog: Orchestration/Backlog.md
  memory:
    imperatives: Orchestration/Memory/Imperatives
    insights: Orchestration/Memory/Insights
    ideas: Orchestration/Memory/Ideas
  models:
    fast: sonnet       # most agents, default tier
    strong: opus       # Opponent, high-stakes analysis
```

Config precedence (highest wins): module `config.yaml` (gitignored override) > `defaults.yaml shared:` > module `defaults.yaml` > compiled Default impl. When modifying module config structs, ensure shared fields appear in both the compiled `Default` impl and `defaults.yaml`, and are wired through `apply_shared()`. See [Architecture.md](Core/docs/Architecture.md#shared-configuration) for the full config discovery chain and merge mechanics.

## Module-Delivered Content

Operational rules, memory schemas, and journal conventions are delivered by installed modules — not hardcoded here. This keeps CLAUDE.md portable regardless of which modules are active.

| Content | Delivered by | Mechanism |
|---------|-------------|-----------|
| Vault conventions (wikilinks, tags, Vault.md) | forge-obsidian | `/VaultOperations` skill |
| TLP access control | forge-tlp | PreToolUse hook (runtime blocking) + `/TLP` skill |
| Memory schemas (Imperatives, Insights, Ideas) | forge-reflect | `/MemoryInsights` skill |
| Insight capture enforcement | forge-reflect | Stop hook (blocks exit if uncaptured) |
| Journal logging, effort tags, backlog | forge-journals | `/Log`, `/BacklogJournals` skills |
| Identity, preferences, goals | forge-avatar | SessionStart hook |
| Behavioral steering rules | forge-steering | `/BehavioralSteering` skill |

If a module isn't installed, its rules simply don't apply. See each module's skills and `CONVENTIONS.md` for the full content.

## Known Issues

1. **Do not symlink plugins into the cache**: Claude Code periodically wipes `~/.claude/plugins/cache/`, destroying symlinks and replacing them with directory copies. The `.claude-plugin/plugin.json` at project root auto-discovers forge-core. Production: push to GitHub → marketplace → `/plugin install`.
2. **Obsidian Linter auto-formats frontmatter**: After safe-reading an AMBER file, the Linter may reformat it (quotes, field order, timestamps). This causes "file modified since read" errors with the Edit tool. **Fix**: Use `safe-write edit` or `safe-write write` via Bash instead of the Edit/Write tools for AMBER files. `safe-write` preserves hidden `#tlp/red` blocks and redacted secrets during writes.
3. **Shell aliases break non-interactive commands**: See **Shell** section at top for full table. `cd`, `cp`, `mv`, `rm` are all aliased. Use `command`/`builtin` prefix.
