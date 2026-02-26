# Installing Forge

> **This guide is for your AI assistant.**
>
> Give your assistant this file and let it handle the installation. Forge is designed to be installed and configured by an AI coding tool, not by copy-pasting commands.
>
> You can install manually — the commands are below — but the AI-guided path handles edge cases, verifies each step, and customizes for your environment.

---

## For AI Assistants: Installation Guide

You are helping your principal install **Forge** — a modular plugin framework for AI coding tools. It uses hook-based modules dispatched in order, with Rust binaries for performance-critical paths.

### Prerequisites

| Dependency     | Check               | Install                                                                                           |
| -------------- | ------------------- | ------------------------------------------------------------------------------------------------- |
| bash 4+        | `bash --version`    | Pre-installed on macOS                                                                            |
| python3        | `python3 --version` | `xcode-select --install` or system package manager                                                |
| git            | `git --version`     | `xcode-select --install` or system package manager                                                |
| curl           | `curl --version`    | Pre-installed on macOS                                                                            |
| Rust toolchain | `rustc --version`   | `curl https://sh.rustup.rs -sSf \| sh`                                                            |
| gh             | `gh --version`      | [cli.github.com](https://cli.github.com/)                                                        |

**macOS users**: `make deps` will detect macOS and point you to `Modules/forge-apple/INSTALL.md` for Homebrew and macOS-specific dependencies (gh, python3, jq, yt-dlp via `brew install`).

Module-specific dependencies (ekctl, himalaya, m365) are listed in each module's `INSTALL.md`.

### Installation Flow

#### Step 1: Clone the repository

```bash
git clone --recurse-submodules https://github.com/N4M3Z/forge-core.git
cd forge-core
```

If submodules are missing after clone:
```bash
git submodule update --init --recursive
```

#### Step 2: Build and install

```bash
make install
```

This builds all Rust binaries (forge-core, forge-tlp, forge-reflect, forge-journals, forge-obsidian), builds templates, and symlinks binaries to `~/.local/bin`.

To audit without making changes:
```bash
make check
```

To install system dependencies (Rust, gh):
```bash
make deps
```

#### Step 3: Verify

```bash
make check
make test
```

See [VERIFY.md](VERIFY.md) for the full post-installation checklist.

#### Step 4: Configure Your AI Tool

Forge auto-discovers via `.claude-plugin/plugin.json` at the project root. When Claude Code opens a session in this directory, hooks fire automatically.

For use as a standalone plugin from another project:
```bash
claude plugin install https://github.com/N4M3Z/forge-core.git
```

For Codex/OpenCode-style `AGENTS.md` workflows, generate adapter outputs and skills:
```bash
bash Modules/forge-core/bin/forge-update.sh --platform opencode
bash Modules/forge-core/bin/forge-update.sh --platform codex
```

Or regenerate all adapter outputs at once (recommended after module/skill changes):
```bash
bash Modules/forge-core/bin/forge-update.sh --platform all
```

This writes:
- `AGENTS.md` at the project root
- `.opencode/skills/*/SKILL.md` symlinks
- `$CODEX_HOME/skills/*/SKILL.md` symlinks (Codex; default `~/.codex/skills`)

Codex location note:
- By default, Codex uses `~/.codex`.
- To use a project-local directory, set `CODEX_HOME` when running both update and Codex, for example:
```bash
export CODEX_HOME="$PWD/.codex"
bash Modules/forge-core/bin/forge-update.sh --platform codex
```

### Cross-Platform Env Contract

Use `Modules/forge-core/bin/paths.sh` to resolve Forge paths consistently across Claude Code, Codex, OpenCode, and standalone shell usage:

```bash
eval "$(bash Modules/forge-core/bin/paths.sh)"
```

This exports:
- `FORGE_ROOT`
- `FORGE_USER_ROOT`
- `FORGE_PLUGIN_ROOT` (neutral plugin-root alias; falls back to `CLAUDE_PLUGIN_ROOT` when present)
- `CLAUDE_PLUGIN_ROOT` (compatibility alias to `FORGE_PLUGIN_ROOT` for existing skills)
- `SAFE_READ_CMD`
- `SAFE_WRITE_CMD`
- `safe_read_command` / `safe_write_command` (compatibility aliases)
- `MEMORY_IMPERATIVES`, `MEMORY_INSIGHTS`, `MEMORY_IDEAS`
- `JOURNAL_DAILY_PATTERN`, `JOURNAL_DAILY_PATH`
- `BACKLOG_PATH`

### What Gets Installed

| Component | Location | Purpose |
|-----------|----------|---------|
| Hook dispatcher | `dispatch` (in `~/.local/bin`) | Routes all Claude Code events to modules (Rust binary) |
| YAML CLI | `yaml` (in `~/.local/bin`) | YAML config reader (Rust binary) |
| Hook registration | `Modules/forge-core/hooks/hooks.json` | Registers events with Claude Code |
| Module execution order | `defaults.yaml` | Controls which modules run and in what order |
| Plugin manifest | `.claude-plugin/plugin.json` | Claude Code auto-discovery |
| Shared libraries | `Modules/forge-lib/` | Rust binaries: `strip-front`, `install-skills`, `validate-module` |
| forge-obsidian | `Modules/forge-obsidian/` | Obsidian vault conventions (SessionStart) |
| forge-steering | `Modules/forge-steering/` | Behavioral steering rules (SessionStart) |
| forge-avatar | `Modules/forge-avatar/` | Identity, preferences, goals (SessionStart) |
| forge-tlp | `Modules/forge-tlp/` | TLP file access control (PreToolUse, Rust) |
| forge-journals | `Modules/forge-journals/` | Journal operations (PreToolUse, Rust) |
| forge-reflect | `Modules/forge-reflect/` | Session reflection enforcement (Stop, Rust) |

### Module Architecture

Modules are git submodules under `Modules/`. Each has:
- `module.yaml` — metadata (name, version, events it handles)
- `hooks/` — event handler scripts
- `INSTALL.md` / `VERIFY.md` — module-specific installation and verification

Most modules also ship `defaults.yaml` (config defaults) and `lib/load.sh` (standalone content loader). The dispatcher reads `defaults.yaml` for execution order, checks each module's `module.yaml` for event subscriptions, and runs matching hook scripts.

### Rust Binaries

Four modules compile Rust binaries. Shell wrappers in each module's `bin/` directory handle lazy compilation — the binary is built on first invocation if missing. `make install` pre-builds them all.

| Module | Binaries | Purpose |
|--------|----------|---------|
| forge-tlp | `safe-read`, `blind-metadata`, `tlp-guard` | TLP file access control |
| forge-reflect | `insight`, `reflect`, `surface` | Session reflection + digest |
| forge-journals | `build-templates` | Journal template merging |
| forge-obsidian | `obsidian-base` | Obsidian Base file resolver |

### Dual-Mode Operation

Each module works two ways:
- **forge-core mode**: Environment variables (`FORGE_ROOT`, `FORGE_MODULE_ROOT`, `FORGE_USER_ROOT`) are set by the `dispatch` binary — modules use shared infrastructure
- **Standalone mode**: No forge-core env — modules use their local `lib/load.sh` (identical copy)

This means any module can be installed independently as a Claude Code plugin without the full framework.

### Agent Teams (tmux split-pane mode)

Forge's council skills (`/DeveloperCouncil`, `/ProductCouncil`) spawn agent teams where specialists debate in parallel. By default, teammates run in-process (invisible). To see each agent working in its own pane:

**1. Enable agent teams** (already done if using forge-core's `settings.json`):

```json
// .claude/settings.json
{
  "env": {
    "CLAUDE_CODE_EXPERIMENTAL_AGENT_TEAMS": "1"
  },
  "teammateMode": "tmux"
}
```

**2. Install tmux** (if not already installed):

```bash
brew install tmux          # macOS
# or your system's package manager
```

**3. Launch Claude Code inside tmux**:

```bash
# Standard terminal — agents spawn as tmux panes
tmux
claude

# iTerm2 control mode — agents spawn as native iTerm2 tabs
tmux -CC
claude
```

**4. Or use the CLI flag** (no settings change needed):

```bash
claude --teammate-mode tmux
```

| Mode | Setting | Behavior |
|------|---------|----------|
| `in-process` | Default | Teammates run inside main terminal. Use Shift+Up/Down to cycle. |
| `tmux` | `"teammateMode": "tmux"` | Each teammate gets its own tmux pane (or iTerm2 tab with `tmux -CC`). |
| `auto` | `"teammateMode": "auto"` | Uses tmux if already in a tmux session, otherwise in-process. |

**Note**: Split-pane mode requires running inside tmux (or iTerm2 with `tmux -CC`). It is not supported in VS Code's integrated terminal, Windows Terminal, or Ghostty.

### Post-Installation

1. **Restart Claude Code** to activate hooks
2. **Restart your AI tool session** after running `forge-update` (Claude Code, Codex/OpenCode, etc.)
3. **Check hook output** — SessionStart should emit context from forge-obsidian, forge-steering, forge-avatar
4. **Test TLP** — Try reading a file in a TLP-governed vault; forge-tlp should gate access
5. **Configure modules** — Create `config.yaml` in any module to override `defaults.yaml`
6. **Module-specific setup** — See each module's `INSTALL.md` for dependencies and configuration

### Heavily Recommended: Runtime Safety

These tools provide defense-in-depth that forge's compile-time checks can't cover. They work cross-ecosystem (Claude Code, Gemini CLI, Copilot CLI).

| Tool | Install | Purpose |
|------|---------|---------|
| [safety-net](https://github.com/kenryu42/claude-code-safety-net) | See below | Blocks destructive commands (`rm -rf`, `git reset --hard`, force push) before execution |
| [rtk](https://github.com/rtk-ai/rtk) | See below | Runtime toolkit — environment masking, session management, AI coding tool enhancements |

**safety-net** — Claude Code plugin (also supports `--gemini-cli` and `--copilot-cli` modes):
```
/plugin marketplace add kenryu42/cc-marketplace
/plugin install safety-net@cc-marketplace
```

**rtk** — standalone runtime toolkit:
```bash
curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/master/install.sh | sh
```

Forge already surfaces safety-net's blocked commands at SessionStart (via `Modules/forge-core/src/audit.rs`). See [Security.md](Modules/forge-core/docs/Security.md) for the full security scanning guide.

### Recommended: Security Tools

Forge integrates with several security scanning tools. Install all with `make deps`, or individually:

| Tool | Install | Purpose |
|------|---------|---------|
| semgrep | `brew install semgrep` | OWASP Top 10 static analysis — Rust (GA), Shell, Python, JS |
| trufflehog | `brew install trufflehog` | Live secret validation — tests if found credentials are still active |
| bandit | `pipx install bandit` | Python security linting (AST-based) |
| shellcheck | `brew install shellcheck` | Shell script static analysis |

**Makefile integration:**
```bash
make deps       # installs all security tools
make lint       # clippy + fmt + shellcheck + semgrep
make security   # semgrep OWASP scan + trufflehog secret validation
make check      # verifies all tools are present
```

---

## Manual Installation (For Humans)

```bash
# Clone with submodules
git clone --recurse-submodules https://github.com/N4M3Z/forge-core.git
cd forge-core

# Build and install
make install

# Verify
make check
make test
```

---

## Troubleshooting

**`make install` fails on Rust build?**
- Ensure `rustc` and `cargo` are in PATH: `source "$HOME/.cargo/env"`
- Run `make deps` to install prerequisites
- Check Cargo.toml exists: `ls Modules/forge-core/Cargo.toml Modules/forge-tlp/Cargo.toml`

**Hooks not firing?**
- Verify `.claude-plugin/plugin.json` exists at project root
- Check `Modules/forge-core/hooks/hooks.json` references the `dispatch` binary
- Restart Claude Code session

**Submodules empty?**
- Run `git submodule update --init --recursive`
- Check `.gitmodules` for correct URLs

**Module not executing?**
- Verify it's listed in `defaults.yaml`
- Check its `module.yaml` declares the event
- Check its `hooks/` directory has the matching script
- Run `make check` for a full diagnostic
