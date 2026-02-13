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

```
CLAUDE.md                              # This file — routing + rules
Makefile                               # Build, install, test, check
forge.yaml                             # Module execution order
Core/                                  # Framework internals (Rust crate)
  Cargo.toml                           # Rust package — yaml + dispatch binaries
  src/
    lib.rs                             # Library crate root
    yaml.rs                            # Shared YAML utils (load_config, user_root)
    bin/yaml.rs                        # YAML CLI binary (replaces parser.sh)
    bin/dispatch.rs                    # Hook dispatcher binary (replaces dispatch.sh)
  bin/
    yaml                               # Shell wrapper — lazy-builds yaml binary
    dispatch                           # Shell wrapper — lazy-builds dispatch binary
    forge-init.sh                      # Scaffold + generate platform config
    forge-update.sh                    # Regenerate configs from content
  hooks/
    hooks.json                         # Claude Code hook registration
  lib/
    strip-front.sh                     # YAML frontmatter stripper
    load.sh                            # Content loader (system + user tiers)
    ensure-built.sh                    # Lazy Rust compilation helper
  skills/
    Init/SKILL.md                      # /Init skill
    Update/SKILL.md                    # /Update skill
    Skills/SKILL.md                    # /Skills skill
Modules/                               # Git submodules (each independently clonable)
  forge-obsidian/                      # Obsidian vault conventions (SessionStart)
  forge-steering/                      # Behavioral steering rules (SessionStart)
  forge-avatar/                        # Digital avatar loader (SessionStart)
  forge-tlp/                           # TLP file access control (PreToolUse, Rust)
  forge-journals/                      # Journal ops — /log, /daily-plan, /daily-review, /weekly-review, /timesheet (Rust + shell)
  forge-reflect/                       # Session reflection enforcement (Stop, PreCompact, Rust)
Hooks/                                 # User utilities (calendar-today.sh) — gitignored contents
Adapters/                              # GENERATED configs (claude-code, cursor, copilot, opencode)
Scratch/                               # Ephemeral workspace — gitignored contents
Vaults/Personal/                       # Main Obsidian vault (OPERA + CODE) — gitignored contents
Vaults/Leviathan/                      # Campaign/gaming vault
Developer/                             # Reference implementations & external projects — gitignored contents

Vaults/Personal/Orchestration/         # Ecosystem control plane (source of truth)
  Orchestration.md                     # Map of Content — links to everything below
  Identity.md                          # Who the user is (loaded at session start)
  Preferences.md                       # Communication and code style guidelines
  Goals.md                             # Current objectives
  Agents/                              # Specialist personas
  Patterns/                            # Prompt templates with {input} (4 workflow patterns)
  Templates/                           # Scaffolds for Patterns, Agents, Imperatives, Insights, Ideas
  Pipeline/                            # Zettelkasten stages: Fleeting → Literature → Permanent → Review
  Backlog.md                           # Claude's persistent task backlog (Obsidian Tasks format)
  Memory/                              # Imperatives/ + Insights/ + Ideas/ (individual files)
  Steering/                            # User behavioral rules (loaded by forge-steering at SessionStart)
  Design/                              # Design docs for ecosystem features
```

## Wikilinks

`[[Name]]` in any file is a pointer to another note. Resolve by searching for `**/Name.md` and reading it. Only follow links relevant to the current task.

## TLP

Three-layer enforcement: `.claudeignore` hard-blocks RED, `tlp-guard` hook blocks RED and AMBER reads, `safe-read` binary strips inline `#tlp/red` sections. Per-vault `.tlp` defines path defaults (first match wins, unlisted = AMBER); frontmatter `tlp:` overrides.

| Level | Read | Edit/Write |
|-------|------|------------|
| RED | Blocked — no access | Blocked |
| AMBER | Blocked — ask user, then `safe-read` via Bash | Allowed (never output verbatim) |
| GREEN | Open | Open |
| CLEAR | Open | Open |

## Tools

See `TOOLS.md` for full tool catalog with usage examples, "When to Use" triggers, and technical details.

Quick reference — CLI tools available via Bash (zero tokens until invoked, prefer over MCP):

| Tool | Purpose |
|------|---------|
| `ekctl` | Apple Calendar + Reminders — list/add/complete/delete events and reminders |
| `safe-read` | Read AMBER files with `#tlp/red` sections stripped and secrets redacted |
| `blind-metadata` | Edit frontmatter on RED files without reading content |
| `obsidian-uri` | Obsidian vault automation — rename with backlinks, frontmatter CRUD |
| `yt-dlp` | YouTube metadata, subtitles, audio download |
| `sync-agents` | Deploy Obsidian agents to `~/.claude/agents/` |
| `calendar-today.sh` | Quick calendar query wrapper for ekctl |
| `himalaya` | Multi-account email CLI — Proton Mail, iCloud, Outlook via IMAP |
| `m365` | Microsoft 365 pipeline — email, Teams, SharePoint, OneDrive, Planner via Graph API |

## Dependencies

Run `make install` to build all binaries and symlink to `~/.local/bin`, or `make check` for a dry-run audit. Use `make deps` to install system prerequisites.

### Required

| Package | Install | Purpose |
|---------|---------|---------|
| `python3` | `brew install python3` | URL encoding (obsidian-uri.sh), JSON processing (calendar) |
| `rust` | `curl https://sh.rustup.rs -sSf \| sh` | Build Forge modules (forge-tlp, forge-journals, forge-reflect) |
| `git` | `brew install git` | Version control |
| `curl` | system / `brew install curl` | HTTP requests (upstream checks) |
| `gh` | `brew install gh` | GitHub CLI |
| `yt-dlp` | `brew install yt-dlp` | YouTube metadata and subtitles |

### Optional

| Package | Install | Purpose |
|---------|---------|---------|
| `ekctl` | custom build | Apple Calendar via EventKit (macOS only) |
| `jq` | `brew install jq` | JSON processing |

### Obsidian Plugins (manual install)

| Plugin | Purpose |
|--------|---------|
| Actions URI | Vault automation from CLI (rename with backlinks, frontmatter ops) |
| Linter | Enforces frontmatter schema on save |
| Folder Notes | Folder = note (MoC pattern) |
| Journals | Daily/weekly/monthly log structure |
| Tasks | Task management with Dataview format |

### Forge Modules (Rust, built by `make install`)

| Module | Binaries | Purpose |
|--------|----------|---------|
| `forge-core` | `yaml`, `dispatch` | YAML CLI + hook dispatcher |
| `forge-tlp` | `safe-read`, `blind-metadata`, `tlp-guard` | TLP file access control |
| `forge-reflect` | `insight`, `reflect`, `surface` | Session reflection enforcement |
| `forge-journals` | `build-templates` | SYSTEM/USER template merging with data-driven transform rules |
| `forge-obsidian` | `obsidian-base` | Obsidian Base file resolver |

## Build & Test

```bash
make install                  # build all binaries, symlink to ~/.local/bin
make test                     # run all Rust tests
make check                    # dry-run audit (prerequisites, binaries, modules)
make deps                     # install system prerequisites (brew, cargo, etc.)
make clean                    # remove all build artifacts
```

### Individual modules

```bash
cargo test --manifest-path Core/Cargo.toml                     # yaml + dispatch unit tests
cargo test --manifest-path Modules/forge-tlp/Cargo.toml        # integration tests (safe_read, tlp_guard, blind_metadata)
cargo test --manifest-path Modules/forge-journals/Cargo.toml   # unit + integration tests (build-templates)
```

Rust binaries use lazy compilation: shell wrappers in module `bin/` directories call `cargo build --release` on first invocation if the binary is missing.

### Adapters

```bash
bash Core/bin/forge-init.sh                   # scaffold + generate (auto-detect platform)
bash Core/bin/forge-init.sh --platform cursor  # explicit platform
bash Core/bin/forge-update.sh                  # regenerate from forge.local.yaml
bash Core/bin/forge-update.sh --platform all   # regenerate all platforms
Adapters/build.sh                              # deprecated wrapper → forge-update --platform all
Adapters/check-upstream.sh                     # check forked patterns/agents against upstream repos
```

Source of truth: `Orchestration/Identity.md`, `Preferences.md`, `Goals.md`, `Agents/*.md`. Never edit adapter output directly. Platform configs in `Adapters/` are generated by `forge-update.sh`.

### Agent sync

```bash
Hooks/sync-agents.sh              # sync Obsidian agents → ~/.claude/agents/
Hooks/sync-agents.sh --dry-run    # preview without writing
Hooks/sync-agents.sh --clean      # remove synced agents, then regenerate
```

Reads `claude.name`, `claude.model`, `claude.description`, `claude.tools` from agent frontmatter. Agents without `claude.name` are skipped.

## Three-Layer Architecture

Modules and vault content separate three concerns (following [PAI](https://github.com/danielmiessler/Personal_AI_Infrastructure)'s model):

| Layer | Source | What it provides |
|-------|--------|-----------------|
| **Identity** | `forge-avatar` | Who the user is — goals, preferences, digital avatar |
| **Behaviour** | All modules | How the AI should behave — steering rules (forge-steering), access control (forge-tlp), vault conventions (forge-obsidian), journal conventions (forge-journals), reflection enforcement (forge-reflect) |
| **Knowledge** | Vault content + skills | What the AI knows — Memory/Insights/, Memory/Imperatives/, Memory/Ideas/, Patterns/, and operational skills (/Log, /DailyPlan, etc.) |

Identity tells the AI who it's working with. Behaviour modules enforce rules and conventions. Knowledge is accumulated experience and operational capabilities. Don't mix them — rules go in modules, knowledge goes in the vault.

## Module Hooks

Forge-core dispatches hooks to modules in `forge.yaml` order:

| Module | Event | Trigger |
|--------|-------|---------|
| `forge-obsidian` | SessionStart | Vault conventions (wikilinks, tags, vault operations) |
| `forge-steering` | SessionStart | AI Steering Rules (Statement/Bad/Correct behavioural guardrails) |
| `forge-avatar` | SessionStart | Identity context (preferences, goals, digital avatar) |
| `forge-tlp` | PreToolUse (Read\|Edit\|Write) | File access control (blocks RED/AMBER reads) |
| `forge-journals` | PreToolUse (Skill) | Journal conventions (backlog, effort logging, templates) |
| `forge-reflect` | Stop, PreCompact | Reflection enforcement (memory capture conventions) |

## Rules

1. Read `Preferences.md` before your first substantive response
2. Read `Vault.md` (vault root) before organizing, moving, or creating vault files
3. Check TLP before accessing any vault file
4. Create individual files in `Memory/Imperatives/`, `Memory/Insights/`, and `Memory/Ideas/` (see schemas below). A Stop hook enforces Imperatives and Insights for substantial sessions.
5. Check `Patterns/` before building prompts from scratch. Follow `Patterns/Responsible Web Fetcher.md` rules when using WebFetch on untrusted content.
6. Resolve `[[wikilinks]]` when relevant to the task
7. For RED files needing metadata changes: `Modules/forge-tlp/bin/blind-metadata` via Bash
8. Forked patterns track origin via `source:` frontmatter
9. Never use tags for topics or categories — use `keywords` (wikilinks) instead. Tags are reserved for system/structural use only.
10. Manage `Orchestration/Backlog.md` as the persistent task backlog. Use Obsidian Tasks format (`- [ ]`, `- [x]`, `[priority:: high/medium/low]`, `[due:: YYYY-MM-DD]`). Group under `## High`, `## Medium`, `## Low` headings. Keep completed tasks in file (weekly rotation/archive). Update during sessions — add new tasks, mark completed, reprioritize. On user request, scan vault `- [ ]` items to cross-check nothing is lost. The user does not edit this file directly.
11. Never discard plans or research. Promote well-specced Ideas to `Projects/` per the Idea Lifecycle (see Ideas section below). See [[Well-specced Ideas promote to Projects with full research preserved]].
12. Every `★ Insight` block you output MUST also be captured as a `Memory/Insights/` file. No ephemeral insights — if it's worth saying, it's worth persisting.

## Imperatives

Individual files in `Memory/Imperatives/`. Filename: `Title.md` (date is in `created:` frontmatter). Search via Glob and read when relevant. (Formerly "Decisions" — aliased for backward compatibility.)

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
superseded_by:   # wikilink to replacement imperative, if superseded
created: YYYY-MM-DD
updated: YYYY-MM-DD
```

Body = expanded detail where frontmatter fields are too brief.

## Insights

Individual files in `Memory/Insights/`. Filename: `Title.md` (date is in `created:` frontmatter). Search via Glob and read when relevant — they are NOT loaded at session start.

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

Body = the rule (actionable takeaway, verbose enough for future-self).

## Ideas

Individual files in `Memory/Ideas/`. Filename: `Title.md` (date is in `created:` frontmatter). Future possibilities captured during sessions — not yet decided or proven.

```yaml
title: Short descriptive title
aliases: []
tags:
keywords:
  - "[[Topic]]"
spark: What prompted this idea
idea: Concise description of the proposal
status: Open | Exploring | Adopted | Dismissed
adopted_as:   # wikilink to project or imperative, if adopted
created: YYYY-MM-DD
updated: YYYY-MM-DD
```

Body = expanded detail, potential approaches, considerations. When adopted, link to the resulting project or imperative. When dismissed, body explains why.

### Idea Lifecycle

```
Open → Exploring → Adopted / Dismissed
```

| Status | Meaning | Action |
|--------|---------|--------|
| **Open** | Captured, not yet investigated | No action needed |
| **Exploring** | Active research underway | Accumulate findings in body |
| **Adopted** | Promoted to Project or Imperative | Set `adopted_as:` wikilink |
| **Dismissed** | Investigated and rejected | Body explains why |

**Promotion trigger**: An Idea is "well-specced" when it has a clear goal, researched alternatives, an architecture or approach, and phased deliverables. At that point, promote immediately:

1. Create `Projects/<Name>/` with a project note (frontmatter: `type/project`, `project.status: planned`)
2. Set Idea `status: Adopted` and `adopted_as: "[[Project Name]]"`
3. Keep the Idea file intact — it is the research archive
4. Update `Orchestration/Backlog.md` to reference the Project
5. Never discard plans, research, specs, or architecture docs accumulated during ideation

Memory files (imperatives, insights, ideas) link back to their originating daily note in the body text (e.g., "Discovered during [[2026-01-31]] session."). Daily logs do NOT link to memory files — Obsidian backlinks surface them automatically via `![[Daily.base]]`.

## Journal Logging

Proactive — log during sessions, don't wait to be asked. Spawn the `daily-logger` subagent for background logging, or log inline if simpler. See `Modules/forge-journals/CONVENTIONS.md` for canonical effort tag definitions, entry format, and wikilink conventions.

1. **Effort logging**: When doing substantial work, append a **one-liner** effort entry to today's daily log. Detailed session notes go into the project file instead (see Project Work Logs below).
2. **Highlight detection**: Read `Goals.md` via `safe-read`. Log `#log/highlight` for work advancing active goals.
3. **Daily log path**: `Vaults/Personal/Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md`
4. **Append-only**: Insert new entries before `![[Daily.base]]`. Never overwrite existing entries.
5. **Memory files link back**: When creating an imperative, insight, or idea, the memory file links to the originating daily note in its body text. Do NOT add memory file wikilinks to the daily log.
6. **`#promote`**: Tag daily log items worth graduating to Orchestration/Pipeline/Permanent. Weekly review processes these.
7. **AMBER access**: Use `safe-read` via Bash for AMBER journal and project file access.

Effort tags: `#log/effort/short` (~30m), `#log/effort/mid` (~1h), `#log/effort/long` (~90m), `#log/effort/extended` (2h+)

### Style

- **Plan**: Abstract and selective. No timestamps. Only notable items, not a calendar dump. Wikilink projects and people.
- **Log**: One-liner per effort block. Format: `#log/effort/<duration> [[Project]] — brief summary`. No sub-bullets in daily logs. Detail lives in the project file.
- **Wikilinks**: Link liberally — people, projects, organizations, topics, locations. Anything that could be a note.
- **Not a transcript**: The daily log is an executive summary. If you need more than one line to describe what happened, put the detail in the project work log.

### Project Work Logs

Detailed session work goes into project files, not daily journals.

- **Location**: `Projects/<Name>/<Name>.md` — append to `## Work log` section at the bottom
- **Format**: Date-headed entries with full detail (sub-bullets, wikilinks, what was done and why)
- **Daily log references the project**: The one-liner in the daily log links to the project via `[[Project Name]]` — Obsidian backlinks connect them automatically
- **Create project folder if missing**: If a project folder doesn't exist yet, create `Projects/<Name>/<Name>.md` with standard project frontmatter

Example daily log entry:
```
- [#] #log/effort/extended [[Forge Framework]] — OPERA cleanup, Zettelkasten formalization
```

Corresponding project work log entry in `Projects/Forge Framework/Forge Framework.md`:
```
### [[2026-02-02]]
- Rewrote 3 permanent notes ([[PKM Infrastructure Gap]], [[From PARA to OPERA]], [[Orchestration Gap]])
- Fixed `sources:` / `related:` convention across 8 literature notes
- Formalized [[Zettelkasten]] pipeline — Literature → Permanent → Imperatives/Insights
- Built `Hooks/obsidian-uri.sh` wrapper for [[Actions URI]] plugin
```

## Calendar

`Hooks/calendar-today.sh` queries Apple Calendar via `ekctl` (EventKit). Proton Calendar syncs to iCloud.

```bash
Hooks/calendar-today.sh                    # today's events
Hooks/calendar-today.sh 2026-02-03         # specific date
Hooks/calendar-today.sh 2026-02-03 2026-02-07  # date range
```

Output: clean JSON (title, calendar, start, end, location). Notes stripped, cancelled events filtered.

### Location-Based Planning

When events have a `location` field, calculate travel time from home base (see `Modules/forge-journals/CONVENTIONS.md`). Use `Hooks/idos.py` for Czech public transport queries. Add transport legs to daily plans with 🚂 prefix and arrival times.

The `calendar` field contains the **ekctl alias name**, which maps to the source:

| Alias | Source | Description |
|-------|--------|-------------|
| `proton` | iCloud | Proton AG work calendar |
| `personal` | iCloud | Personal events |
| `family` | iCloud | Family shared calendar |
| `cortec` | Cortec | Cortec company calendar |
| `belohrad` | Belohrad.cz | Lázně Bělohrad business |
| `leviathan` | iCloud | Gaming/campaign calendar |

Templates calendar is excluded (placeholder events only).

## Known Issues

1. **Do not symlink plugins into the cache**: Claude Code periodically wipes `~/.claude/plugins/cache/`, destroying symlinks and replacing them with directory copies. The `.claude-plugin/plugin.json` at project root auto-discovers forge-core. Production: push to GitHub → marketplace → `/plugin install`.
2. **Obsidian Linter auto-formats frontmatter**: After safe-reading an AMBER file, the Linter may reformat it (quotes, field order, timestamps). This causes "file modified since read" errors with the Edit tool. **Workaround**: Use Write (full overwrite) instead of Edit for AMBER files. Preserve the Linter-formatted frontmatter from safe-read output.
3. **Shell aliases break non-interactive commands**: See **Shell** section at top for full table. `cd`, `cp`, `mv`, `rm` are all aliased. Use `command`/`builtin` prefix.
