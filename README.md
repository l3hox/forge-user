# forge-core

Write your AI context once. Generate configs for any coding tool.

Forge-core is a framework for maintaining AI session context as plain markdown files — editable in Obsidian, version-controlled in Git, and compiled into platform-specific configs for Claude Code, Cursor, Copilot, OpenCode, or whatever ships next.

## Principles

**Your content is the source of truth, not the platform config.** Every AI coding tool expects a different file format: CLAUDE.md, .cursorrules, copilot-instructions.md, AGENTS.md. If you use more than one — or switch between them — you maintain parallel copies that drift. Forge inverts this: you write once in standard markdown, and an adapter layer generates whatever each platform needs.

**Obsidian-native but not Obsidian-dependent.** Content files are plain markdown with YAML frontmatter. Any editor works. But the file format is designed to be a first-class citizen in Obsidian: wikilinks for cross-referencing, frontmatter for metadata, folder structure that maps to vault organization. Graph view, backlinks, and Obsidian plugins give you the best UI for managing interconnected content like identity, goals, agents, and memory — without requiring Obsidian-specific features in the format itself.

**No platform lock-in.** Forge-core owns the content pipeline. It controls how content is loaded, transformed, and delivered — not the AI coding tool. If a new tool appears tomorrow, you add an adapter function. Your content, steering rules, and module library stay the same.

**Progressive disclosure by default.** Not everything needs to be in the system prompt. Modules emit lightweight metadata at session start (name + "use when" trigger). Full content loads on demand. This keeps token budgets small and lets the AI pull context only when relevant.

### Design constraints

These are non-negotiables that guide implementation decisions:

- **Markdown is the only content format** — no JSON blobs, no custom DSLs, no binary formats. If it can't be read in a text editor, it doesn't belong here.
- **Modules are independently clonable** — each is a git submodule with its own plugin.json. They work standalone or orchestrated through forge-core.
- **Shell scripts are the default** — compiled tools (Rust) are reserved for performance-critical paths. New features start as shell, graduate to Rust when proven.
- **Fail-open for non-critical paths** — if a module can't load, the session continues. Only security-critical hooks (TLP) are fail-closed.
- **Content resolution is a chain** — external vault > project content > scaffold templates. Power users point at their Obsidian vault; new users get working defaults.

## Architecture

```
Core/                              # Framework engine (Rust lib structure)
├── Cargo.toml                     # Rust package skeleton
├── src/lib.rs                     # Library crate root
├── bin/
│   ├── dispatch.sh                # Universal hook dispatcher
│   ├── forge-init.sh              # Platform detection + scaffolding
│   └── forge-update.sh            # Config regeneration from content
├── hooks/
│   └── hooks.json                 # Claude Code hook registration
├── lib/
│   ├── strip-front.sh             # Frontmatter stripper
│   ├── parser.sh                  # YAML config parser
│   ├── load.sh                    # Content loader (load_context)
│   └── ensure-built.sh            # Lazy Rust compilation helper
├── skills/
│   ├── init/SKILL.md              # /forge-init skill
│   └── update/SKILL.md            # /forge-update skill
└── test.sh                        # Core library tests (52 tests)

Modules/                           # Git submodules (independently clonable)
├── forge-obsidian/                # Obsidian vault conventions (SessionStart)
├── forge-steering/                # Behavioral steering rules (SessionStart)
├── forge-avatar/                  # Digital avatar + scaffolding templates (SessionStart)
├── forge-tlp/                     # TLP file access control (PreToolUse, Rust)
├── forge-journals/                # Journal ops (PreToolUse, Rust + shell)
└── forge-reflect/                 # Session reflection (Stop, PreCompact, Rust)

Adapters/                          # Generated output (never edit directly)
├── claude-code/CLAUDE.md
├── cursor/rules/*.mdc             # Modular Cursor rules
├── copilot/copilot-instructions.md
└── opencode/AGENTS.md + forge-plugin.ts
```

## Three-Tier Loading

Content loading follows PAI's progressive disclosure model. At session start, modules emit only Tier 1 metadata — a lightweight index that tells the AI what content exists and when to use it. The body (Tiers 2+3) is loaded on demand.

| Tier | Purpose | Loaded when | Cost |
|------|---------|-------------|------|
| **1 — Metadata** | Discovery and routing (`name`, `description` with USE WHEN triggers) | Session start (always) | ~30 tokens/module |
| **2 — System content** | Module defaults in `src/` (ALL CAPS filenames) | On demand | ~100-500 tokens |
| **3 — User content** | Vault customizations via config paths | On demand | varies |

Example SessionStart output (metadata index only):

```
---
name: Obsidian Conventions
description: USE WHEN working with Obsidian vault files.
---
---
name: Steering Rules
description: USE WHEN making implementation decisions.
---
```

The AI reads full content when it encounters a matching situation, using its native file-reading capability.

### Content Delivery by Provider

| Provider | Session start | Body loading | Mechanism |
|----------|--------------|--------------|-----------|
| **Claude Code** | Metadata (hook or native skill discovery) | Skill tool or Read tool | Lazy |
| **OpenCode** | Metadata (hook via `forge-plugin.ts`) | Read tool | Lazy |
| **Cursor / Copilot** | Baked into static config | Already inline | Eager |

Claude Code has native skill discovery — auto-loads skill frontmatter at session start without hooks. For providers with hook support, the SessionStart hook emits metadata via `--index-only`. For providers without hooks, `Adapters/build.sh` bakes full content into static config files.

## Module Standard

Every module follows this layout:

```
module-name/
├── module.yaml              # Tier 1: name, version, events
├── config.yaml              # Content paths (system + user) + metadata mapping
├── src/
│   └── SYSTEM.md            # Tier 2: system content (ALL CAPS = module-provided)
├── hooks/
│   ├── hooks.json           # Claude Code hook registration (standalone mode)
│   └── <event>.sh           # Hook scripts — call load_context
├── lib/
│   └── load.sh              # Context loader (standalone fallback, self-contained)
└── .claude-plugin/
    └── plugin.json          # Plugin discovery (standalone mode)
```

### config.yaml

```yaml
system:                       # Tier 2: loaded first
  - src/SYSTEM.md

user: []                      # Tier 3: loaded after system

# Metadata mapping (Airbyte/dbt convention): output field = key, source = value.
# Multi-value sources: name: [name, title] — first match wins.
# Omit to strip all frontmatter (backward compatible).
metadata:
  name: title
  description: description
```

Path resolution: module-local first (`$MODULE_ROOT/path`), project-root fallback (`$PROJECT_ROOT/path`).

## Core Libraries

### load.sh

Content loader. Ships with every module as `lib/load.sh` (standalone fallback). Core version wins when `FORGE_LIB` is set.

```bash
source load.sh
load_context "$MODULE_ROOT" "$PROJECT_ROOT"                  # metadata + body
load_context "$MODULE_ROOT" "$PROJECT_ROOT" "Section"        # with ## header
load_context "$MODULE_ROOT" "$PROJECT_ROOT" --index-only     # metadata only (for hooks)
```

`--index-only` emits only the transformed metadata block (between `---` delimiters), suppressing the body. Use this in SessionStart hooks so the body is lazy-loaded by the provider.

### parser.sh

YAML config reader. Pure bash + awk, no yq dependency.

```bash
source parser.sh
parse_yaml_value  FILE KEY [DEFAULT]       # scalar value
parse_yaml_list   FILE KEY                 # array items (one per line)
parse_yaml_map    FILE KEY                 # key-value pairs (tab-separated)
resolve_path      PATH MOD_ROOT PROJ_ROOT  # module-local → project fallback
```

`parse_yaml_map` supports list values: `name: [name, title]` emits one row per item for first-match-wins fallback chains.

### dispatch.sh

Routes hook events to modules in `forge.yaml` order. Checks `module.yaml` `events` field for Tier 1 routing (falls back to file-existence check).

```bash
bash Core/bin/dispatch.sh SessionStart    # fire SessionStart hooks
bash Core/bin/dispatch.sh PreToolUse      # fire PreToolUse hooks
```

## Testing

```bash
bash Core/test.sh    # 52 tests: parser, loader, transform, dispatch, integration
```

## Setup

```bash
./setup.sh           # full bootstrap (deps, Rust modules)
./setup.sh --check   # dry-run audit
```
