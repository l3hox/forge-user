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

| Dependency | Check | Install |
|-----------|-------|---------|
| bash 4+ | `bash --version` | Pre-installed on macOS (via Homebrew if needed) |
| python3 | `python3 --version` | `brew install python3` or `xcode-select --install` |
| git | `git --version` | `brew install git` |
| curl | `curl --version` | Pre-installed on macOS |
| Rust toolchain | `rustc --version` | `curl https://sh.rustup.rs -sSf \| sh` |
| Homebrew | `brew --version` | `/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"` |

Optional: `jq` (JSON processing), `gh` (GitHub CLI), `yt-dlp` (YouTube metadata), `ekctl` (Apple Calendar).

### Installation Flow

#### Step 1: Clone the repository

```bash
git clone --recurse-submodules <repo-url> ~/.forge
cd ~/.forge
```

If submodules are missing after clone:
```bash
git submodule update --init --recursive
```

#### Step 2: Build and install

```bash
make install
```

This builds all Rust binaries (forge-core, forge-tlp, forge-reflect, forge-journals), builds templates, and symlinks binaries to `~/.local/bin`.

To audit without making changes:
```bash
make check
```

To install system dependencies (Homebrew, Rust, optional tools):
```bash
make deps
```

#### Step 3: Verify

```bash
make check
make test
```

#### Step 4: Configure Claude Code

Forge auto-discovers via `.claude-plugin/plugin.json` at the project root. When Claude Code opens a session in this directory, hooks fire automatically.

For use as a standalone plugin from another project:
```bash
claude plugin install <repo-url>
```

### What Gets Installed

| Component | Location | Purpose |
|-----------|----------|---------|
| Hook dispatcher | `Core/bin/dispatch` | Routes all Claude Code events to modules (Rust binary) |
| YAML CLI | `Core/bin/yaml` | YAML config reader (Rust binary, replaces parser.sh) |
| Hook registration | `Core/hooks/hooks.json` | Registers events with Claude Code |
| Module execution order | `forge.yaml` | Controls which modules run and in what order |
| Plugin manifest | `.claude-plugin/plugin.json` | Claude Code auto-discovery |
| Shared libraries | `Core/lib/` | `strip-front.sh`, `ensure-built.sh` |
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
- `defaults.yaml` — shipped config; user creates `config.yaml` to override
- `lib/load.sh` — standalone content loader (identical copy of `Core/lib/load.sh`)

The dispatcher reads `forge.yaml` for execution order, checks each module's `module.yaml` for event subscriptions, and runs matching hook scripts.

### Rust Binaries

Three modules compile Rust binaries. Shell wrappers in each module's `bin/` directory handle lazy compilation — the binary is built on first invocation if missing. `make install` pre-builds them all.

| Module | Binaries | Purpose |
|--------|----------|---------|
| forge-tlp | `safe-read`, `blind-metadata`, `tlp-guard` | TLP file access control |
| forge-reflect | `insight`, `reflect` | Session reflection |
| forge-journals | `build-templates` | Journal template merging |

### Dual-Mode Operation

Each module works two ways:
- **forge-core mode**: Environment variables (`FORGE_ROOT`, `FORGE_MODULE_ROOT`, `FORGE_USER_ROOT`) are set by the `dispatch` binary — modules use shared infrastructure
- **Standalone mode**: No forge-core env — modules use their local `lib/load.sh` (identical copy)

This means any module can be installed independently as a Claude Code plugin without the full framework.

### Post-Installation

1. **Restart Claude Code** to activate hooks
2. **Check hook output** — SessionStart should emit context from forge-obsidian, forge-steering, forge-avatar
3. **Test TLP** — Try reading a file in a TLP-governed vault; forge-tlp should gate access
4. **Configure modules** — Create `config.yaml` in any module to override `defaults.yaml`

---

## Manual Installation (For Humans)

```bash
# Clone with submodules
git clone --recurse-submodules <repo-url>
cd forge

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
- Check Cargo.toml exists: `ls Core/Cargo.toml Modules/forge-tlp/Cargo.toml`

**Hooks not firing?**
- Verify `.claude-plugin/plugin.json` exists at project root
- Check `Core/hooks/hooks.json` references the `dispatch` binary
- Restart Claude Code session

**Submodules empty?**
- Run `git submodule update --init --recursive`
- Check `.gitmodules` for correct URLs

**Module not executing?**
- Verify it's listed in `forge.yaml`
- Check its `module.yaml` declares the event
- Check its `hooks/` directory has the matching script
- Run `make check` for a full diagnostic
