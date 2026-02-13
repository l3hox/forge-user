# TOOLS.md

CLI tools available in this ecosystem. Invoked via Bash. Zero tokens until called — prefer over MCP.

Run `make install` to build all Rust binaries, or `make check` for a dry-run audit.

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

## obsidian-base — Obsidian Base file resolver

**Location:** `Modules/forge-obsidian/bin/obsidian-base <file.base> [options]`

**Usage:**
```bash
Modules/forge-obsidian/bin/obsidian-base "/path/to/File.base"              # JSONL output
Modules/forge-obsidian/bin/obsidian-base "/path/to/File.base" --view Table # one view only
Modules/forge-obsidian/bin/obsidian-base "/path/to/File.base" --paths      # file paths only
Modules/forge-obsidian/bin/obsidian-base "/path/to/File.base" --paths | wc -l  # count matches
Modules/forge-obsidian/bin/obsidian-base "/path/to/File.base" | jq 'select(.tags | contains(["type/item"]))'
```

**When to use:**
- User asks "what does this Base show?" or "what's in my inventory?"
- Querying vault notes by frontmatter, tags, paths, or links
- A `.base` file is referenced and you want to resolve it
- Need filtered/sorted note lists for any vault operation

**Technical details:**
- Auto-discovers vault root by walking up from `.base` file
- Evaluates the same filter DSL Obsidian uses: `file.*`, `property.*`, `this.*`, string methods, `contains()`, `hasTag()`, `hasLink()`
- JSONL output: one JSON object per matched note per view
- ~1s for full vault scan

---

## build-templates — Journal template merger

**Location:** `Modules/forge-journals/bin/build-templates`

**Usage:**
```bash
Modules/forge-journals/bin/build-templates                    # merge SYSTEM + USER templates
```

**When to use:**
- After modifying journal template definitions in forge-journals
- Template changes aren't reflected in daily/weekly note creation

**Technical details:**
- Merges SYSTEM templates (module defaults) with USER templates (vault customizations)
- Applies data-driven transform rules from module config
- Outputs built templates to `templates/built/` directory
- Called automatically by forge-journals PreToolUse hook

---

## daily-gather — Daily routine data collector

**Location:** `Modules/forge-journals/bin/daily-gather --plan | --review [--date YYYY-MM-DD]`

**Usage:**
```bash
Modules/forge-journals/bin/daily-gather --plan                # collect data for daily planning
Modules/forge-journals/bin/daily-gather --review              # collect data for daily review
Modules/forge-journals/bin/daily-gather --plan --date 2026-02-15  # specific date
```

**When to use:**
- Daily planning or review sessions (called by /DailyPlan and /DailyReview skills)
- Need standardized calendar, backlog, reminders, and goals data

**Technical details:**
- Reads config from forge-journals config.yaml/defaults.yaml
- Outputs structured sections: META, CALENDAR, BACKLOG, GOALS, REMINDERS
- Handles missing tools gracefully (errors become warnings)
- Same data collection every time — deterministic, no AI variability

---

## surface — Session metadata renderer

**Location:** `Modules/forge-reflect/bin/surface` (auto-invoked at SessionStart)

**When to use:**
- Not invoked manually — runs at SessionStart via forge-reflect hook

**Technical details:**
- Renders compact session context: yesterday's journal gaps, overdue backlog, stale ideas, captured tabs
- Provides the AI with continuity between sessions
- Rust binary in forge-reflect module

---

## forge-init.sh / forge-update.sh — Platform config generators

**Location:** `Core/bin/forge-init.sh`, `Core/bin/forge-update.sh`

**Usage:**
```bash
bash Core/bin/forge-init.sh                         # auto-detect platform, scaffold, generate
bash Core/bin/forge-init.sh --platform cursor        # explicit platform
bash Core/bin/forge-init.sh --external-vault /path   # use existing Obsidian vault
bash Core/bin/forge-update.sh                        # regenerate configs from content
bash Core/bin/forge-update.sh --platform all          # regenerate all platforms
```

**When to use:**
- Setting up Forge for a new AI coding platform
- After editing Identity.md, Preferences.md, or Goals.md
- Content changes need to propagate to platform configs

**Technical details:**
- forge-init: detects platform, scaffolds content templates, creates forge.local.yaml, generates config
- forge-update: reads forge.local.yaml, merges SYSTEM defaults with user content, writes adapter output
- Supported: claude-code, cursor, copilot, opencode

---

## list-skills.sh — Skill discovery

**Location:** `Core/bin/list-skills.sh`

**Usage:**
```bash
bash Core/bin/list-skills.sh                        # list all discovered skills
```

**When to use:**
- Checking which skills are registered and active
- Verifying a new skill was discovered after creation

**Technical details:**
- Reads `plugin.json` skills array, scans each directory for `SkillName/SKILL.md`
- Extracts `name:` and `description:` from frontmatter
- Prints aligned table: name + truncated description

---

## music-playlists.sh — Apple Music playlist automation

**Location:** `Hooks/music-playlists.sh`, `Hooks/music-playlists-fill.sh`

**Usage:**
```bash
bash Hooks/music-playlists.sh                       # create playlists from scene files
bash Hooks/music-playlists-fill.sh                  # fill incomplete playlists
```

**When to use:**
- Creating/updating Apple Music playlists for D&D campaign scenes
- After adding albums to Apple Music library (re-run to match missing tracks)

**Technical details:**
- Creates playlists inside `folder playlist "Setting - TTRPG"` via AppleScript
- Idempotent — deletes existing playlists, creates fresh
- Tracks matched by searching Apple Music library (MISS = not in library yet)
- music-playlists-fill.sh retries MISSed tracks after library additions

---

## steer — Steering content lister

**Location:** `Modules/forge-steering/bin/steer <module_root>`

**When to use:**
- Not invoked manually — called from SKILL.md `!` backtick blocks via DCI

**Technical details:**
- Reads module config.yaml for `steering:` paths
- Lists files and trees directories found in the config
- Used by forge-steering to discover external behavioral rules

---

## Hook binaries (not invoked directly)

These run automatically via Claude Code hooks and are not called manually:

| Binary | Module | Hook | Purpose |
|--------|--------|------|---------|
| `tlp-guard` | forge-tlp | PreToolUse | Enforces TLP on Read/Edit/Write operations |
| `insight`, `reflect` | forge-reflect | Stop, PreCompact | Blocks session exit without memory capture |
| `session-start.sh` | forge-avatar | SessionStart | Loads identity, preferences, goals into context |

---

## himalaya — Multi-account email CLI

**Location:** `/opt/homebrew/bin/himalaya`

**Usage:**
```bash
himalaya --account outlook envelope list                   # list messages (Outlook)
himalaya --account proton envelope list                    # list messages (Proton Mail)
himalaya --account icloud envelope list                    # list messages (iCloud)
himalaya envelope list --folder INBOX --max-width 120      # inbox with wider output
himalaya message read <id>                                 # read full message
himalaya envelope list --query "from:name@example.com"     # search
```

**When to use:**
- Reading email from Proton Mail, iCloud Mail, or Outlook
- Searching across multiple email accounts
- Email triage — extracting follow-ups, action items

**Technical details:**
- v1.1.0 — Rust-based, IMAP + SMTP + PGP
- Config: `~/.config/himalaya/config.toml`
- Proton Mail via Proton Bridge (`127.0.0.1:1143`)
- iCloud via IMAP (`imap.mail.me.com:993`) + app-specific password
- Outlook via IMAP (`outlook.office365.com:993`) + OAuth 2.0
- **Status:** Installed, accounts not yet configured

---

## m365 — Microsoft 365 pipeline

**Location:** `/opt/homebrew/bin/m365` (via npm global)

**Usage:**
```bash
# Email
m365 outlook message list --folderName inbox --output json
m365 outlook message list --folderName inbox --output json --query "[?isRead==\`false\`].{subject:subject,from:from.emailAddress.name,received:receivedDateTime}"
m365 outlook message list --folderName inbox --startTime 2026-02-10T00:00:00Z --output json

# Teams
m365 teams chat list --output json
m365 teams chat message list --chatId <id> --output json

# SharePoint
m365 spo site list --output json
m365 spo file list --webUrl <url> --folder <path> --output json

# Admin
m365 status                                                # check connection
m365 login --appId <id> --authType deviceCode              # re-authenticate
m365 logout                                                # clear session
```

**When to use:**
- Email triage on Bělohrad inbox (`martin.zeman@belohrad.cz`)
- Reading Teams chat messages, meeting threads, channel discussions
- SharePoint — documents, sites, lists, access requests
- OneDrive file access
- Planner / Todo task management
- Any Microsoft 365 Graph API operation

**Technical details:**
- v11.4.0 — 21 Outlook, 372 SharePoint, 71 Teams, 31 Planner, 10 Todo, 8 OneDrive commands
- Auth: device code flow via custom Azure Entra app (`c54f7a65-b3a5-461e-a2b8-264edc2f3929`)
- Tenant: Bělohrad (`50a1400f-eb66-4c2e-8c1f-3bf8f62ab461`)
- Permissions: Mail.Read/Write, Sites.Read/Write.All, User.Read, Chat.Read, ChannelMessage.Read.All, Team.ReadBasic.All, Channel.ReadBasic.All
- Token refreshes automatically; re-login needed only after permission changes
- "Allow public client flows" must be enabled on the Entra app (no client secret)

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
