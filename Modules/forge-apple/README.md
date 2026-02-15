# forge-apple

Apple platform integration for macOS. Currently provides Safari tab capture; Calendar and Reminders via ekctl are planned.

## Status

**Partial scaffold.** Safari automation is implemented and working. Calendar and Reminders integration depends on `ekctl` (a custom EventKit CLI) which is not yet bundled.

| Capability | Status | Tool |
|-----------|--------|------|
| Safari tabs | Implemented | `bin/safari-tabs.sh` (AppleScript + SQLite) |
| Calendar | Planned | `ekctl` (EventKit) |
| Reminders | Planned | `ekctl` (EventKit) |

## Layer

**Behaviour** — part of forge-core's three-layer architecture (Identity / Behaviour / Knowledge). No active hooks yet (`events: []`).

## Layout

```
forge-apple/
├── .claude-plugin/plugin.json    # Claude Code plugin registration
├── bin/
│   └── safari-tabs.sh            # Tab capture (local via AppleScript, iCloud via CloudTabs.db)
├── hooks/
│   └── hooks.json                # Empty — no active hooks
├── skills/
│   └── Safari/
│       ├── SKILL.md              # /Safari — tab capture, Reading List, bookmarks
│       └── CaptureTabs.md        # Operation: snapshot tabs to dated archive
├── module.yaml                   # Module metadata
├── INSTALL.md                    # Installation guide
└── VERIFY.md                     # Post-install verification
```

## Skills

| Skill | Purpose |
|-------|---------|
| `Safari` | Tab capture, Reading List, and bookmark operations (macOS) |

### Safari tab capture

Snapshots all open Safari tabs — local Mac windows and iCloud tabs from other devices — into a dated markdown archive. The `surface` binary (forge-reflect) reads these archives for its Rediscovery pool.

```bash
bash bin/safari-tabs.sh --export   # markdown output: [Title](URL) grouped by device
bash bin/safari-tabs.sh --count    # summary counts only
```

- Local tabs require Safari to be running (AppleScript)
- Cloud tabs read `~/Library/Safari/CloudTabs.db` (SQLite, no Safari needed)

## Planned: Calendar and Reminders

When `ekctl` is available, forge-apple will provide:
- Calendar event queries and creation via EventKit
- Reminder list management (create, complete, delete)
- SessionStart hook emitting today's calendar context
- `calendar-today.sh` wrapper for quick calendar queries

`ekctl` is a custom-built macOS binary using the EventKit framework. It is not yet part of this module.

### Calendar usage (when ekctl is installed)

```bash
ekctl list calendars                                          # all calendars + reminder lists
ekctl list events --calendar work --from 2026-02-03 --to 2026-02-07
ekctl list reminders --list <uuid> --completed false
ekctl add event --calendar <alias> --title "..." --start <iso> --end <iso>
ekctl add reminder --list <uuid> --title "..." [--due <iso>] [--priority 1|5|9]
ekctl complete reminder <uuid>
ekctl delete event <uuid>
ekctl alias set <name> <calendar-uuid>                        # register a friendly alias
```

Quick wrapper:

```bash
Hooks/calendar-today.sh                         # today's events
Hooks/calendar-today.sh 2026-02-03              # specific date
Hooks/calendar-today.sh 2026-02-03 2026-02-07   # date range
```

Output: clean JSON (title, calendar, start, end, location). Notes stripped, cancelled events filtered.

### Calendar aliases

The `calendar` field in output contains an **ekctl alias name**. Configure via `ekctl alias set <name> <calendar-uuid>`. Common examples: `work`, `personal`, `family`, `gaming`.

### Location-based planning

When events have a `location` field, calculate travel time from home base (see `Modules/forge-journals/CONVENTIONS.md`). Add transport legs to daily plans with arrival times.

### Apple Music (Hooks/, not committed)

`music-playlists.sh` and `music-playlists-fill.sh` create and manage Apple Music playlists via AppleScript. Used for D&D campaign scene playlists. See `TOOLS.md` (gitignored) for usage.
