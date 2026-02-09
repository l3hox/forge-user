# TOOLS.md

CLI tools available in this ecosystem. Invoked via Bash. Zero tokens until called — prefer over MCP.

Run `./setup.sh` to install dependencies and build all Rust binaries, or `./setup.sh --check` for a dry-run audit.

---

## ekctl — Apple Calendar + Reminders

**Location:** `/opt/homebrew/bin/ekctl`

**Usage:**
```bash
ekctl list calendars                                          # all calendars + reminder lists
ekctl list events --calendar proton --from 2026-02-03 --to 2026-02-07  # events by alias
ekctl list reminders --list <uuid> --completed false          # open reminders in a list
ekctl add event --calendar <alias> --title "..." --start <iso> --end <iso>
ekctl add reminder --list <uuid> --title "..." [--due <iso>] [--priority 1|5|9]
ekctl complete reminder <uuid>
ekctl delete event <uuid>
ekctl alias set <name> <calendar-uuid>                        # register a friendly alias
Hooks/calendar-today.sh                                       # today's events (wrapper)
Hooks/calendar-today.sh 2026-02-03 2026-02-07                 # date range
```

**Calendar aliases:** proton, personal, family, cortec, belohrad, leviathan

**Reminder lists (by UUID):**
| List | UUID |
|------|------|
| Tasks | `15E0FC8E-B73E-4C37-A98F-9EA3C2CB1C02` |
| Work | `5D5FD3CC-FCF7-4491-9C73-5FC4B140AF76` |
| Shopping | `8B6D8585-53CF-406F-9201-FB5FA8F001FC` |
| Family | `FEA741DF-9C85-4116-ABBA-34EC391F8440` |

**When to use:**
- Weekly planning or daily planning — query calendar, list reminders
- User mentions a meeting, event, or appointment
- Triage reminders into Backlog or Shopping
- Log effort entries that should reference calendar events
- User asks "what's on my calendar" or "what reminders do I have"

**Output:** JSON (machine-readable). Pipe through `python3 -c` or `jq` for formatting.

---

## safe-read — TLP-aware file reader

**Location:** `Modules/forge-tlp/bin/safe-read <path>`

**Usage:**
```bash
Modules/forge-tlp/bin/safe-read /path/to/file.md
```

**When to use:**
- Reading any AMBER-classified vault file (after user grants permission)
- Reading files that may contain `#tlp/red` inline sections
- Any file read where secret detection is desired (API keys, tokens)

**Technical details:**
- Strips content between `#tlp/red` markers
- Detects and redacts secrets: Anthropic, OpenAI, GitHub, GitLab, Slack, AWS key prefixes
- Returns clean content safe for AI context
- Stderr warning when secrets are detected

---

## blind-metadata — RED file frontmatter editor

**Location:** `Modules/forge-tlp/bin/blind-metadata <command> <directory> <key> [value]`

**Usage:**
```bash
Modules/forge-tlp/bin/blind-metadata set /path/to/dir key value
Modules/forge-tlp/bin/blind-metadata get /path/to/dir key
Modules/forge-tlp/bin/blind-metadata has /path/to/dir key
```

**When to use:**
- Editing frontmatter on RED files (content must never be read)
- Bulk metadata operations across a directory

---

## obsidian-uri — Obsidian vault automation

**Location:** `Hooks/obsidian-uri.sh <command> [args]`

**Usage:**
```bash
Hooks/obsidian-uri.sh rename "Old Name" "New Name"            # rename with backlink updates
Hooks/obsidian-uri.sh props-set "Note Name" key value          # set frontmatter property
Hooks/obsidian-uri.sh props-remove "Note Name" key             # remove frontmatter property
Hooks/obsidian-uri.sh create "Note Name" --content "..."       # create a note
Hooks/obsidian-uri.sh open "Note Name"                         # open in Obsidian
```

**When to use:**
- Renaming a vault note (preserves all backlinks via Obsidian)
- Frontmatter CRUD that should trigger Obsidian Linter
- Creating notes that need Obsidian template processing

**Dependency:** Obsidian Actions URI plugin must be installed and enabled.

---

## sync-agents — Deploy agents to Claude Code

**Location:** `Hooks/sync-agents.sh [--dry-run] [--clean]`

**Usage:**
```bash
Hooks/sync-agents.sh              # sync all agents from Orchestration/Agents/
Hooks/sync-agents.sh --dry-run    # preview what would change
Hooks/sync-agents.sh --clean      # remove previously synced agents
```

**When to use:**
- After creating or modifying agent files in `Orchestration/Agents/`
- Agent changes aren't reflected in Claude Code sessions

**Technical details:** Reads agent frontmatter (`claude.name`, `claude.model`, `claude.description`, `claude.tools`) and generates Claude Code agent definitions at `~/.claude/agents/`.

---

## yt-dlp — YouTube metadata and subtitles

**Location:** `/opt/homebrew/bin/yt-dlp`

**Usage:**
```bash
yt-dlp --write-auto-sub --skip-download <url>                 # subtitles only
yt-dlp --dump-json <url>                                      # metadata as JSON
yt-dlp -f "bestaudio" --extract-audio --audio-format mp3 <url>  # audio download
```

**When to use:**
- User shares a YouTube link for analysis
- Extracting transcripts for the Pipeline (Literature notes)
- Getting video metadata (title, description, duration)

---

## calendar-today.sh — Calendar query wrapper

**Location:** `Hooks/calendar-today.sh [start_date] [end_date]`

**Usage:**
```bash
Hooks/calendar-today.sh                         # today's events
Hooks/calendar-today.sh 2026-02-03              # specific date
Hooks/calendar-today.sh 2026-02-03 2026-02-07   # date range
```

**When to use:**
- Quick calendar overview (simpler than raw ekctl)
- Daily/weekly planning sessions

**Technical details:** Queries all aliased calendars (proton, personal, family, cortec, belohrad, leviathan). Strips notes, filters cancelled events. Output: clean JSON with title, calendar, start, end, location.

---

---

## discord-convert.sh — Discord JSON to Markdown

**Location:** `Hooks/discord-convert.sh <input-path>`

**Usage:**
```bash
Hooks/discord-convert.sh Vaults/Personal/Inbox/Discord/raw/          # convert all exports
Hooks/discord-convert.sh Vaults/Personal/Inbox/Discord/raw/Server/   # one server
Hooks/discord-convert.sh Vaults/Personal/Inbox/Discord/raw/Server/general.json  # one file
Hooks/discord-convert.sh --user "martin" --context 5 Inbox/Discord/raw/  # my messages + context
Hooks/discord-convert.sh --dry-run Inbox/Discord/raw/                # preview without writing
Hooks/discord-convert.sh --force Inbox/Discord/raw/                  # overwrite existing files
```

**When to use:**
- After running DiscordChatExporter to export channels as JSON
- User says "convert Discord exports", "process Discord messages"
- Periodic archival workflow: export → convert → triage

**Technical details:**
- Input: DiscordChatExporter JSON files from `Inbox/Discord/raw/`
- Output: Markdown with YAML frontmatter to `Inbox/Discord/{server}/{channel}--{date}.md`
- Deduplicates by message ID — safe to re-run on overlapping exports
- `--user` filters to specified user's messages + N surrounding for context
- JSON source files are never modified or deleted
- Requires `jq`

**Companion tool:** `Hooks/discord/DiscordChatExporter.Cli` (v2.46.0, self-contained macOS ARM64 binary).

---

## discord-export.sh — Discord channel exporter

**Location:** `Hooks/discord-export.sh <command> [args...]`

**Usage:**
```bash
Hooks/discord-export.sh guilds                                       # list servers
Hooks/discord-export.sh channels -g GUILD_ID                         # list channels
Hooks/discord-export.sh export -c CHANNEL_ID                         # export one channel
Hooks/discord-export.sh exportguild -g GUILD_ID --include-threads all  # export entire server
Hooks/discord-export.sh export -c CHANNEL_ID --after "2026-02-01"    # with date filter
Hooks/discord-export.sh export -c CHANNEL_ID --media --reuse-media   # with attachments
```

**When to use:**
- Exporting Discord channels/servers for archival
- User says "download Discord messages", "export Discord"

**Technical details:**
- Wraps DiscordChatExporter.Cli (v2.46.0) at `Hooks/discord/`
- Loads `DISCORD_TOKEN` from `.env` at project root (RED — `.claudeignore` blocked)
- Defaults to JSON format, output to `Inbox/Discord/raw/%G/%C.json`
- Works with bot tokens (ToS-safe) or user tokens (access to all servers you're in)

---

## idos.py — Czech public transport search

**Location:** `Hooks/idos.py <from> <to> [options]`

**Usage:**
```bash
Hooks/idos.py "Úvaly" "Praha Masarykovo n."                    # now
Hooks/idos.py "Úvaly" "Praha hl.n." --time 14:00              # specific time
Hooks/idos.py "Praha" "Brno" --date 10.2.2026 --time 08:00    # specific date
Hooks/idos.py "Praha" "Brno" --arrive                          # search by arrival time
Hooks/idos.py "Praha" "Brno" --json                            # machine-readable output
```

**When to use:**
- User asks about train/bus schedules in Czech Republic
- Planning travel to/from appointments
- User mentions Úvaly, Praha, Czech trains, IDOS, jízdní řády

**Technical details:**
- Scrapes idos.cz (no API key needed)
- Searches all transport types: trains, buses, MHD, flights
- Returns departure/arrival times for next 3 connections

---

## Hook binaries (not invoked directly)

These run automatically via Claude Code hooks and are not called manually:

| Binary | Module | Hook | Purpose |
|--------|--------|------|---------|
| `tlp-guard` | forge-tlp | PreToolUse | Enforces TLP on Read/Edit/Write operations |
| `insight`, `reflect` | forge-reflect | Stop, PreCompact | Blocks session exit without memory capture |
| `session-start.sh` | forge-avatar | SessionStart | Loads identity, preferences, goals into context |

---

## External tools

| Tool | Install | Purpose |
|------|---------|---------|
| `gh` | `brew install gh` | GitHub CLI — PRs, issues, repos, API |
| `python3` | `brew install python3` | URL encoding, JSON processing |
| `rust`/`cargo` | `curl https://sh.rustup.rs -sSf \| sh` | Build Rust plugins |
| `git` | `brew install git` | Version control |
| `jq` | `brew install jq` | JSON processing (optional) |
| `curl` | system | HTTP requests |
