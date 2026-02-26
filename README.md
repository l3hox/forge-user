# forge-user

Personal AI ecosystem — orchestration framework, module dispatch, vault integration.

Write your AI context once. Generate configs for any coding tool. Forge is a framework for maintaining AI session context as plain markdown — editable in Obsidian, version-controlled in Git, and compiled into platform-specific configs for Claude Code, Cursor, Copilot, OpenCode, Codex, or whatever ships next.

## What It Does

You write identity, preferences, and goals as markdown files. Forge compiles them into CLAUDE.md, .cursorrules, copilot-instructions.md, or AGENTS.md — whatever your coding tool expects.

Modules add behaviour on top: file access control ([TLP](https://en.wikipedia.org/wiki/Traffic_Light_Protocol) — prevents the AI from reading sensitive files), daily journaling, session reflection, AI steering rules, Obsidian vault conventions. Skills give the AI operational capabilities it can pull on demand: `/Log`, `/DailyPlan`, `/CreateSkill`, `/Draft`, `/Promote`.

Everything loads progressively — only ~30 tokens per module at session start, full content on demand.

> `CLAUDE.md` and `AGENTS.md` are generated outputs — do not edit directly. Modify your content in `Orchestration/` and run `forge-update.sh` to regenerate.

## Quickstart

```bash
git clone --recursive https://github.com/N4M3Z/forge-user
cd forge-user
make deps                              # install Rust toolchain, check for gh
make install                           # build all binaries (~3-5 min first time), symlink to ~/.local/bin

# Initialize for your AI coding tool:
bash Modules/forge-core/bin/forge-init.sh            # auto-detect platform

# See what's available:
# Open Claude Code and type /Skills
```

Edit the scaffolded files in `Orchestration/` (Identity.md, Preferences.md, Goals.md), then regenerate:

```bash
bash Modules/forge-core/bin/forge-update.sh
```

If you already have an Obsidian vault, point Forge at it:

```bash
bash Modules/forge-core/bin/forge-init.sh --external-vault ~/path/to/vault
```

### Your First Skill

Skills are markdown files that teach the AI new capabilities. Here's a minimal example:

```markdown
# skills/Greet/SKILL.md
---
name: Greet
description: Greet the user. USE WHEN hello, hi, greet, good morning.
---

When triggered, greet the user warmly and ask how you can help today.
```

Create the file, restart Claude Code, and type "hello" — the Greet skill activates. For a full skill authoring guide with Dynamic Context Injection (executable lines that pull in live data) and the Draft/Promote lifecycle, use `/CreateSkill`.

## Modules

| Module | Layer | Purpose |
|--------|-------|---------|
| [forge-avatar](Modules/forge-avatar/) | Identity | Digital avatar — preferences, goals, self-knowledge |
| [forge-steering](Modules/forge-steering/) | Behaviour | AI Steering Rules (Statement/Bad/Correct format) |
| [forge-obsidian](Modules/forge-obsidian/) | Behaviour | Obsidian vault conventions + project lifecycle |
| [forge-tlp](Modules/forge-tlp/) | Behaviour | Traffic Light Protocol — file access control (Rust) |
| [forge-journals](Modules/forge-journals/) | Behaviour | Journal operations — daily plans, effort logging, timesheets (Rust) |
| [forge-reflect](Modules/forge-reflect/) | Behaviour | Session reflection + memory enforcement (Rust) |
| [forge-apple](Modules/forge-apple/) | Platform | Safari tab capture, Calendar + Reminders via ekctl (macOS) |
| [forge-core](Modules/forge-core/) | Skills | Module building — skill/agent/module/hook scaffolding + operational tools |
| [forge-dev](Modules/forge-dev/) | Skills | Developer discipline — code quality, testing, defensive programming, git |
| [forge-learn](Modules/forge-learn/) | Skills | Learning progression — 7-level learning path with guided skills |
| [forge-text](Modules/forge-text/) | Skills | Text processing — 12 utility skills for content transformation |

Platform integrations for Microsoft 365, Google Workspace, and Proton Mail are scaffolded but not yet implemented.

## Configuration

Forge uses the same `defaults.yaml` / `config.yaml` pattern at every level:

| File | Purpose | Tracked |
|------|---------|---------|
| `defaults.yaml` | Committed project config — module order, shared paths | Yes |
| `config.yaml` | Your local override — vault path, custom module list | No (gitignored) |

To point Forge at your Obsidian vault, create `config.yaml`:

```yaml
user:
  root: ~/path/to/vault
```

## Build & Test

```bash
make deps        # install Rust toolchain, check for gh
make install     # build all binaries, symlink to ~/.local/bin
make test        # run all Rust tests
make check       # dry-run audit (prerequisites, binaries, modules)
make clean       # remove all build artifacts
make uninstall   # remove symlinks from ~/.local/bin
```

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md) for the module standard, skill authoring, and code style.

## Architecture

See [ARCHITECTURE.md](ARCHITECTURE.md) for the full technical reference: dispatch flow, content delivery, DCI, config precedence, and module standard.

## License

[EUPL-1.2](LICENSE)
