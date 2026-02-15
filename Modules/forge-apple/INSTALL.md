# forge-apple — Installation

> **For AI agents**: This guide covers installation of forge-apple — the Apple platform adapter (macOS only). It also serves as the macOS dependency guide for forge-core.

## As part of forge-core (submodule)

Already included as a submodule. No build step required — this module uses shell scripts only.

Ensure the module is listed in `defaults.yaml`:

```yaml
modules:
  - forge-apple    # Platform — Safari tab capture, Calendar + Reminders via ekctl (macOS)
```

## Standalone (Claude Code plugin)

```bash
claude plugin install forge-apple
```

## What gets installed

| Component | Purpose |
|-----------|---------|
| `bin/safari-tabs.sh` | Capture Safari tab snapshots for session context |
| `skills/Safari/` | Safari automation (tab capture, Reading List, bookmarks) |

## Dependencies

| Dependency | Required | Install | Purpose |
|-----------|----------|---------|---------|
| macOS | Yes | — | EventKit framework, AppleScript, Safari CloudTabs.db |
| Homebrew | Recommended | [brew.sh](https://brew.sh/) | macOS package manager for dependencies below |
| ekctl | Planned | Custom build (see [ekctl repo](https://github.com/N4M3Z/ekctl)) | Apple Calendar + Reminders via EventKit |

### Installing Homebrew

Homebrew is the recommended way to install system dependencies on macOS. If `make deps` reports it as missing:

```bash
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
```

### macOS system dependencies via Homebrew

These tools are used by forge-core and its modules. On macOS, Homebrew is the easiest way to install them:

```bash
brew install gh           # GitHub CLI — PRs, issues, API (used by forge-core)
brew install python3      # URL encoding, JSON processing (used by forge-core)
brew install git          # usually pre-installed via Xcode CLT, but brew version is newer
brew install jq           # JSON processing (used by forge-obsidian)
brew install yt-dlp       # YouTube metadata and subtitles (used by forge-obsidian)
```

On non-macOS systems, install these via your system package manager or their official installers.

### ekctl (planned)

`ekctl` provides CLI access to Apple Calendar and Reminders via the EventKit framework. It is macOS-only and requires a custom build. Not yet integrated into this module.

## Configuration

### Calendar aliases

Configure calendar aliases via `ekctl` (when available):

```bash
ekctl alias set work <calendar-uuid>
ekctl alias set personal <calendar-uuid>
ekctl alias list    # show configured aliases
```

### Reminder list UUIDs

Set reminder list UUIDs in `.env` (gitignored):

```bash
REMINDER_TASKS=<uuid>
REMINDER_WORK=<uuid>
```

Discover UUIDs with `ekctl list calendars`.

## Verify

See [VERIFY.md](VERIFY.md) for the post-installation checklist.
