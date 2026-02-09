# forge-core

Framework for modular AI session context. Dispatches hooks to modules, loads content with metadata transformation, works across providers.

## Architecture

```
Core/
├── dispatch.sh              # Universal hook dispatcher (routes events to modules)
├── parser.sh                # Shared YAML config parser
├── load.sh                  # Shared content loader (load_context)
├── strip-front.sh           # Frontmatter stripper (standalone)
├── ensure-built.sh          # Lazy Rust compilation helper
├── hooks.json               # Claude Code hook registration
└── test.sh                  # Core library tests (52 tests)

Modules/                     # Git submodules (independently clonable)
├── forge-obsidian/          # Obsidian vault conventions (SessionStart)
├── forge-steering/          # Behavioral steering rules (SessionStart)
├── forge-avatar/            # Digital avatar loader (SessionStart)
├── forge-tlp/               # TLP file access control (PreToolUse, Rust)
├── forge-journals/          # Journal ops (PreToolUse, Rust + shell)
└── forge-reflect/           # Session reflection (Stop, PreCompact, Rust)

Adapters/                    # Provider-specific config generators
├── claude-code/             # CLAUDE.md
├── opencode/                # AGENTS.md + forge-plugin.ts
├── cursor/                  # .cursorrules
└── copilot/                 # copilot-instructions.md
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
