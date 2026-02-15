# forge-apple — Verification

> **For AI agents**: Complete this checklist after installation. Every check must pass before declaring the module installed.

## Dependencies

```bash
command -v ekctl && echo "ekctl available" || echo "MISSING ekctl (macOS only, custom build)"
```

## Manual checks

### Calendar access

```bash
ekctl list calendars
# Should list available calendars with UUIDs
```

### Reminders access

```bash
ekctl list reminders --list tasks
# Should list reminders from the configured list
```

### Safari tabs

```bash
bash Modules/forge-apple/bin/safari-tabs.sh
# Should output current Safari tab URLs (macOS only)
```

## Expected results

- `ekctl` binary available and authorized for Calendar + Reminders access
- Calendar aliases configured for common calendars
- Reminder list UUIDs set in `.env`
- Safari tab capture works (if Safari is running)
