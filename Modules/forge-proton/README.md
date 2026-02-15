# forge-proton

Proton suite integration — Proton Mail via himalaya IMAP, Proton Calendar, Proton Drive. Scaffold only, not yet implemented.

## Status

**Scaffold.** Module structure exists but no code, hooks, or skills are implemented. All `provides:` capabilities are `false`.

| Capability | Status | Planned tool |
|-----------|--------|-------------|
| Proton Mail | Not started | `himalaya` (IMAP via Proton Mail Bridge) |
| Proton Calendar | Not started | TBD |
| Proton Drive | Not started | TBD |

## Layer

**Behaviour** — part of forge-core's three-layer architecture (Identity / Behaviour / Knowledge). No active hooks (`events: []`).

## Layout

```
forge-proton/
├── .claude-plugin/plugin.json    # Claude Code plugin registration
├── hooks/
│   └── hooks.json                # Empty — no active hooks
├── skills/                       # Empty — no skills yet
├── module.yaml                   # Module metadata
├── INSTALL.md                    # Installation guide
└── VERIFY.md                     # Post-install verification
```

## Planned tool

[himalaya](https://github.com/pimalaya/himalaya) — cross-platform CLI email client supporting IMAP/SMTP. Proton Mail access requires [Proton Mail Bridge](https://proton.me/mail/bridge) running locally to expose IMAP on localhost.
