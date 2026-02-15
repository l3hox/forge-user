# forge-google

Google Workspace integration — Gmail, Calendar, Drive, Docs. Scaffold only, not yet implemented.

## Status

**Scaffold.** Module structure exists but no code, hooks, or skills are implemented. All `provides:` capabilities are `false`.

| Capability | Status | Planned tool |
|-----------|--------|-------------|
| Gmail | Not started | TBD |
| Calendar | Not started | TBD |
| Tasks | Not started | TBD |
| Drive/Docs | Not started | TBD |

## Layer

**Behaviour** — part of forge-core's three-layer architecture (Identity / Behaviour / Knowledge). No active hooks (`events: []`).

## Layout

```
forge-google/
├── .claude-plugin/plugin.json    # Claude Code plugin registration
├── hooks/
│   └── hooks.json                # Empty — no active hooks
├── skills/                       # Empty — no skills yet
├── module.yaml                   # Module metadata
├── INSTALL.md                    # Installation guide
└── VERIFY.md                     # Post-install verification
```
