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

## Quickstart

```bash
git clone --recursive https://github.com/N4M3Z/forge-core
cd forge-core
make deps                              # install Rust toolchain, check for gh
make install                           # build all binaries, symlink to ~/.local/bin

# Initialize for your AI coding tool:
bash Core/bin/forge-init.sh            # auto-detect platform
# or: bash Core/bin/forge-init.sh --platform cursor

# Edit your identity (scaffolded in Orchestration/):
$EDITOR Orchestration/Identity.md      # who you are
$EDITOR Orchestration/Preferences.md   # communication + code style
$EDITOR Orchestration/Goals.md         # mission + objectives

# Regenerate platform configs after editing:
bash Core/bin/forge-update.sh
```

If you already have an Obsidian vault with your content, point Forge at it:

```bash
bash Core/bin/forge-init.sh --external-vault ~/path/to/vault
```

Run `make check` to verify prerequisites, binaries, and modules are in place.

## Architecture

```
Core/                              # Framework engine (Rust lib + binaries)
├── Cargo.toml                     # Rust package — yaml + dispatch binaries
├── src/
│   ├── lib.rs                     # Library crate root
│   ├── yaml.rs                    # YAML loading, user_root resolution, find_forge_root
│   ├── project.rs                 # ProjectConfig — shared config from forge.yaml
│   └── bin/
│       ├── yaml.rs                # YAML CLI binary (replaces parser.sh)
│       └── dispatch.rs            # Hook dispatcher binary (replaces dispatch.sh)
├── bin/
│   ├── yaml                       # Shell wrapper with lazy build
│   ├── dispatch                   # Shell wrapper with lazy build
│   ├── forge-init.sh              # Platform detection + scaffolding
│   └── forge-update.sh            # Config regeneration from content
├── hooks/
│   └── hooks.json                 # Claude Code hook registration
├── lib/
│   ├── strip-front.sh             # Frontmatter stripper
│   └── ensure-built.sh            # Lazy Rust compilation helper
├── skills/
│   ├── Init/SKILL.md              # /Init — scaffold + generate platform config
│   ├── Update/SKILL.md            # /Update — regenerate configs from content
│   ├── Skills/SKILL.md            # /Skills — list all registered skills
│   └── Permissions/SKILL.md       # /Permissions — audit settings.local.json
Makefile                           # Build, install, test (replaces setup.sh)

Modules/                           # Git submodules (independently clonable)
├── forge-avatar/                  # Identity — digital avatar, preferences, goals (SessionStart)
├── forge-steering/                # Behaviour — AI Steering Rules (SessionStart)
├── forge-obsidian/                # Behaviour — Obsidian vault conventions (SessionStart)
├── forge-tlp/                     # Behaviour — TLP file access control (PreToolUse, Rust)
├── forge-journals/                # Behaviour — journal conventions + ops (PreToolUse, Rust + shell)
└── forge-reflect/                 # Behaviour — reflection enforcement + memory (Stop, PreCompact, Rust)

Adapters/                          # Generated output (never edit directly)
├── claude-code/CLAUDE.md
├── cursor/rules/*.mdc             # Modular Cursor rules
├── copilot/copilot-instructions.md
└── opencode/AGENTS.md + forge-plugin.ts
```

## Three-Layer Architecture

Modules and vault content separate three concerns (following [PAI](https://github.com/danielmiessler/Personal_AI_Infrastructure)'s model):

| Layer | Source | Purpose |
|-------|--------|---------|
| **Identity** | `forge-avatar` | Who the user is — goals, preferences, digital avatar |
| **Behaviour** | All modules | How the AI should behave — steering rules, access control, vault conventions, journal conventions, reflection enforcement |
| **Knowledge** | Vault content + skills | What the AI knows — accumulated insights, imperatives, ideas, patterns, and operational skills |

**Identity** is loaded once at session start. **Behaviour** modules enforce rules and conventions — forge-steering uses Statement/Bad/Correct format (adopted from [PAI](https://github.com/danielmiessler/Personal_AI_Infrastructure)'s AI Steering Rules) for AI guardrails; other modules enforce domain-specific conventions (TLP access, vault operations, journal formatting, reflection capture). **Knowledge** lives in the vault as Memory files and Patterns, loaded on demand.

This separation prevents the common failure mode where identity, behavioural rules, and accumulated knowledge all get mixed into a single "system prompt" blob.

### Example: Statement/Bad/Correct rule (forge-steering)

```markdown
### Simplicity First

**Statement:** Prefer shell scripts over compiled tools, existing tools over new abstractions.

**Bad:** Build a Rust CLI to parse YAML when `grep` + `awk` would work.

**Correct:** Start with the simplest tool that solves the problem. Only escalate
when the simple approach demonstrably fails.
```

Each rule has three parts: a Statement (what should happen), a Bad example (concrete wrong behavior), and a Correct example (concrete right behavior). This format gives the AI unambiguous behavioral anchors.

### Vault Behaviour Workspace

Behavioural skills can be authored in an Obsidian vault for iterative editing, then promoted to modules for GitHub distribution:

```
Vault workspace (Obsidian-visible)     Module (GitHub-shareable)
Orchestration/Skills/                  Modules/forge-steering/skills/
├── MyNewRule/SKILL.md  ──/Promote──►  ├── MyNewRule/SKILL.md
                        ◄──/Draft───   └── BehavioralSteering/SKILL.md

Orchestration/Upstream/                (symlinks, Linter-excluded)
└── MyNewRule/ ──────────────────────► Modules/forge-steering/skills/MyNewRule/
```

- `/Draft <SkillName>` pulls a module skill into the vault for editing
- `/Promote <SkillName>` pushes a vault skill back to its target module
- `source_module:` frontmatter tracks provenance during drafting

`forge-update.sh` auto-injects the vault workspace (`Orchestration/Skills/`) into `plugin.json` when it contains active drafts (subdirectories with `SKILL.md` files). The workspace path is configured in `forge-steering/config.yaml` under `steering:`. Promoted skills get symlinks in `Orchestration/Upstream/` (excluded from Obsidian Linter) for read-only visibility.

## Skills

Skills are markdown files (`SKILL.md`) that define operational capabilities. Claude Code discovers them via `plugin.json` at session start, loading only frontmatter (Tier 1). Full content loads on demand when relevant.

| Module | Skill | Purpose |
|--------|-------|---------|
| **Core** | `/Init` | Scaffold + generate platform config |
| **Core** | `/Update` | Regenerate configs from content |
| **Core** | `/Skills` | List all registered skills |
| **Core** | `/Permissions` | Audit and clean settings.local.json |
| **forge-obsidian** | `/ObsidianConventions` | Vault file conventions (wikilinks, tags, frontmatter) |
| **forge-obsidian** | `/VaultOperations` | TLP, patterns, preferences for vault work |
| **forge-obsidian** | `/Draft` | Pull a module skill into vault for editing |
| **forge-obsidian** | `/Promote` | Push a vault skill back to its module |
| **forge-steering** | `/BehavioralSteering` | AI guardrails in Statement/Bad/Correct format |
| **forge-tlp** | `/TLP` | TLP classification and access rules |
| **forge-tlp** | `/SafeRead` | Runtime redaction tools (safe-read, blind-metadata) |
| **forge-tlp** | `/SecretScan` | Commit-time secret scanning with gitleaks |
| **forge-journals** | `/Log` | Append effort entry to daily journal |
| **forge-journals** | `/DailyPlan` | Generate daily plan from calendar + backlog |
| **forge-journals** | `/DailyReview` | End-of-day journal review |
| **forge-journals** | `/WeeklyReview` | Weekly summary and goal tracking |
| **forge-journals** | `/Timesheet` | Generate timesheet from effort entries |
| **forge-journals** | `/BacklogJournals` | Backlog management and journal conventions |
| **forge-reflect** | `/InsightCheck` | Check for uncaptured insights |
| **forge-reflect** | `/SessionReflect` | End-of-session reflection prompt |
| **forge-reflect** | `/MemoryInsights` | Memory capture conventions (insights, imperatives, ideas) |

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

## Content Delivery

Forge-core has two parallel content delivery channels: **hooks** for event-driven enforcement, and **skills** for on-demand context. They're complementary — hooks enforce rules automatically (TLP blocking, reflection checks), while skills provide context the AI pulls when relevant.

### Hook Pipeline

```
Claude Code event (e.g., PreToolUse)
  → Core/hooks/hooks.json                    # registered with Claude Code
    → Core/bin/dispatch PreToolUse           # Rust dispatcher binary
      → forge.yaml                           # module execution order
        → forge-tlp/hooks/pre-tool-use.sh    # first handler: TLP gate
        → forge-journals/hooks/pre-tool-use.sh  # second handler: journal conventions
```

All Claude Code hook events route through a single `hooks.json` to the `dispatch` binary, which reads `forge.yaml` for the list of enabled modules and their execution order. Each module's `module.yaml` declares which events it handles.

**Output modes** (determined by event type):

| Mode | Events | Behaviour |
|------|--------|-----------|
| `concatenate` | SessionStart, PreCompact | All module outputs combined and emitted |
| `gate` | PreToolUse, Stop, SubagentStop | First exit code 2 blocks the action |
| `passive` | All others | Best-effort, output ignored |

**Event routing priority**: `config.yaml` events (if present) → `module.yaml` events → hook file existence. Setting `events: []` in config.yaml explicitly disables all hooks for that module.

### Skill Pipeline (Claude Code)

Claude Code discovers skills natively — no hooks needed:

```
Session start
  → plugin.json lists skill directories
    → Claude Code reads SKILL.md frontmatter (Tier 1: ~30 tokens each)
      → AI decides skill is relevant
        → Claude Code loads full SKILL.md body
          → DCI lines execute, injecting dynamic content
```

The key difference from hooks: skills are **lazy**. Frontmatter loads at session start (~30 tokens), but the full body only loads when the AI encounters a matching situation.

### DCI (Dynamic Context Injection)

SKILL.md files can contain executable lines that run when the skill body is loaded:

```markdown
---
name: ObsidianConventions
description: Vault conventions. USE WHEN working with Obsidian vault files.
---

## Obsidian Conventions

- Use [[wikilinks]] liberally
- Tags are reserved for system/structural use only

!`"${CLAUDE_PLUGIN_ROOT}/hooks/skill-load.sh" 2>/dev/null`
!`"${CLAUDE_PLUGIN_ROOT}/Modules/forge-obsidian/hooks/skill-load.sh" 2>/dev/null`
```

Lines starting with `` !` `` are executed by Claude Code at skill-load time. Their stdout is injected inline into the skill content. This is how skills pull in dynamic content without hardcoding it.

**Two paths for standalone vs orchestrated mode**: Each SKILL.md has two DCI lines — one for when the module is the plugin root (standalone), one for when forge-core is the plugin root (orchestrated via `plugin.json`). The `2>/dev/null` ensures the non-matching path fails silently.

### skill-load.sh

Every module ships a `hooks/skill-load.sh` that DCI calls. It does two things:

1. **External steering** — calls `forge-steering/bin/steer` to inject content from configured `steering:` paths (vault directories, User.md overrides)
2. **User overrides** — cats the module's `User.md` file (gitignored) for personal customizations

```bash
#!/usr/bin/env bash
# Standard skill-load.sh pattern
MODULE_ROOT="$(builtin cd "$(dirname "$0")/.." && pwd)"
PROJECT_ROOT="${FORGE_ROOT:-$(builtin cd "$MODULE_ROOT/../.." && pwd)}"

# External steering (if forge-steering available)
STEER="$PROJECT_ROOT/Modules/forge-steering/bin/steer"
if [ -x "$STEER" ]; then "$STEER" "$MODULE_ROOT"; fi

# User overrides
USER_MD="$MODULE_ROOT/User.md"
if [ -f "$USER_MD" ]; then cat "$USER_MD"; fi
```

forge-steering's own `skill-load.sh` is special — it reads `steering:` paths from `config.yaml`, walks those directories, strips frontmatter, and emits all vault steering content. This is how vault-authored behavioural rules get injected into the `BehavioralSteering` skill at load time.

### Putting It Together

A complete request lifecycle touching both channels:

```
1. Session start
   ├── Hook: dispatch SessionStart
   │   ├── forge-obsidian/session-start.sh → metadata index (non-Claude-Code providers)
   │   ├── forge-steering/session-start.sh → metadata index
   │   └── forge-avatar/session-start.sh   → identity context
   └── Skills: plugin.json → SKILL.md frontmatter loaded (Claude Code native)

2. User asks to edit a vault file
   ├── Hook: dispatch PreToolUse
   │   └── forge-tlp/pre-tool-use.sh → TLP gate (allow/block)
   └── Skill: ObsidianConventions loads on demand
       └── DCI: skill-load.sh → injects vault steering + User.md

3. Session end
   └── Hook: dispatch Stop
       └── forge-reflect/stop.sh → insight + reflect binaries
           → blocks if substantial work without memory writes
```

## Core Libraries

### load.sh

Content loader used by SessionStart hooks for non-Claude-Code providers. Ships with every module as `lib/load.sh` (standalone fallback). Core version wins when `FORGE_LIB` is set.

```bash
source load.sh
load_context "$MODULE_ROOT" "$PROJECT_ROOT"                  # metadata + body
load_context "$MODULE_ROOT" "$PROJECT_ROOT" "Section"        # with ## header
load_context "$MODULE_ROOT" "$PROJECT_ROOT" --index-only     # metadata only (for hooks)
```

`--index-only` emits only the transformed metadata block (between `---` delimiters), suppressing the body. Use this in SessionStart hooks so the body is lazy-loaded by the provider.

### yaml (binary)

YAML config reader. Rust binary with shell wrapper for lazy build.

```bash
Core/bin/yaml value  FILE KEY [DEFAULT]       # scalar value
Core/bin/yaml list   FILE KEY                 # array items (one per line)
Core/bin/yaml map    FILE KEY                 # key-value pairs (tab-separated)
Core/bin/yaml nested FILE PARENT CHILD [DEFAULT]  # nested value
```

`map` supports list values: `name: [name, title]` emits one row per item for first-match-wins fallback chains.

### dispatch (binary)

Universal hook dispatcher. Routes Claude Code events to forge modules in `forge.yaml` order.

```bash
Core/bin/dispatch SessionStart    # fire SessionStart hooks
Core/bin/dispatch PreToolUse      # fire PreToolUse hooks
Core/bin/dispatch Stop --prompt   # collect Hook.md files from matching modules
```

#### Dispatch flow

```
Claude Code Event (e.g. PreToolUse)
       │
       ▼
  hooks.json ──► dispatch <EventName>
       │
       ├── 1. Resolve forge root
       │      CLAUDE_PLUGIN_ROOT → FORGE_ROOT → exe ancestor
       │
       ├── 2. Parse forge.yaml
       │      user.root  → FORGE_USER_ROOT
       │      modules:   → ordered module list
       │
       ├── 3. Filter modules (3-tier event check)
       │      Tier 0: config.yaml events:  (authoritative if present)
       │      Tier 1: module.yaml events:  (fallback)
       │      Tier 2: hook file exists     (last resort)
       │
       ▼  For each matching module, run hooks/<event>.sh with:
  ┌────────────────────────────────────────┐
  │  Environment variables:                │
  │    FORGE_ROOT ......... project dir    │
  │    FORGE_MODULE_ROOT .. module dir     │
  │    FORGE_LIB ......... Core/lib/      │
  │    FORGE_USER_ROOT ... vault root     │
  │                                        │
  │  Stdin: JSON payload from Claude Code  │
  └────────────────────────────────────────┘
       │
       ▼
  Output mode (determined by event type):
  ┌─────────────┬──────────────────────────────────────────┐
  │ Concatenate │ All stdout combined and emitted          │
  │             │ (SessionStart, PreCompact)               │
  ├─────────────┼──────────────────────────────────────────┤
  │ Gate        │ First exit(2) blocks action, chain stops │
  │             │ (PreToolUse, Stop, SubagentStop)         │
  ├─────────────┼──────────────────────────────────────────┤
  │ Passive     │ Best-effort, output discarded            │
  │             │ (PostToolUse, SessionEnd, Notification)  │
  └─────────────┴──────────────────────────────────────────┘
```

The 3-tier event check prevents unnecessary script execution. Setting `events: []` in a module's `config.yaml` explicitly disables all hooks — useful for temporarily silencing a module without removing it from `forge.yaml`.

`--prompt` mode skips hook execution entirely — it collects `skills/*/Hook.md` files from matching modules and prints them. Used by hooks that need to append AI instructions after binary output.

## Shared Configuration

Modules that need vault topology paths (journal locations, backlog, memory directories, tool commands) read them from `forge.yaml`'s `shared:` section — the single source of truth for project-level paths.

```yaml
# forge.yaml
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
```

Without this, every module that needs `backlog` or `journal.daily` would hardcode the same paths in its own `defaults.yaml` — and when the user moves their journal directory, they'd have to update every module. The `shared:` section eliminates that duplication.

### How modules consume shared config

`ProjectConfig` (in `Core/src/project.rs`) loads the `shared:` section. Modules call `ProjectConfig::load()` during their own `Config::load()` and merge shared values into their config:

```
forge.yaml ──► ProjectConfig::load()
                      │
                      ▼
Module config ──► Config::load()
                      │
                      ├── 1. Deserialize config.yaml or defaults.yaml
                      │      (module-specific settings + shared path defaults)
                      │
                      ├── 2. Resolve user_root
                      │      (vault content root for path resolution)
                      │
                      └── 3. apply_shared(ProjectConfig)
                             For each shared field:
                               if value == compiled default → use forge.yaml value
                               if value ≠ compiled default → keep it (was overridden)
```

### Config precedence

```
    Highest ──► 1. Module config.yaml     (gitignored user override)
                │
                2. forge.yaml shared:     (project-level source of truth)
                │
                3. Module defaults.yaml   (module-shipped defaults)
                │
    Lowest  ──► 4. Compiled Default impl  (no files needed, last resort)
```

The merge mechanism is `apply_if_default(target, compiled_default, project_value)`: it only overwrites `target` when it equals `compiled_default` AND `project_value` is non-empty. This means:

- A `config.yaml` override changes the value away from compiled default, so it's never overwritten
- `forge.yaml shared:` fills in fields the module didn't explicitly change
- Modules work standalone (without forge.yaml) using their `defaults.yaml` values
- Each module still ships shared path defaults in `defaults.yaml` for standalone plugin use

### Config discovery

`ProjectConfig::load()` and standalone binaries find `forge.yaml` via `find_forge_root()`:

```
FORGE_ROOT env ──► CLAUDE_PROJECT_ROOT env ──► current working dir
      │                    │                         │
      └────────────────────┴─────────────────────────┘
                           │
              First directory containing forge.yaml
```

This means binaries work in three contexts:
1. **Via dispatch** — `FORGE_ROOT` is set from `CLAUDE_PLUGIN_ROOT`
2. **Via Claude Code plugin** — `CLAUDE_PROJECT_ROOT` is set automatically
3. **Standalone CLI** — discovers from current working directory

### User root resolution

Vault-relative paths (journal, backlog, memory) need an absolute base. The user root resolution chain:

```
FORGE_USER_ROOT env ──► forge.yaml user.root ──► cwd fallback
        │                       │                      │
  (set by dispatch)    (project_root + user.root)  (resolve_path)
```

Dispatch resolves `user.root` from `forge.yaml` and passes it to modules via `FORGE_USER_ROOT`. Standalone binaries discover it via `find_forge_root()` + `user.root` extraction.

## Testing

```bash
make test    # Rust tests: Core (yaml + dispatch), forge-tlp, forge-journals, forge-reflect
```

## Setup

```bash
make install    # build all binaries, symlink to ~/.local/bin
make check      # dry-run audit (prerequisites, binaries, modules)
make deps       # install Rust toolchain, check for gh
```
