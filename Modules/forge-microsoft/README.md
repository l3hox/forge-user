# forge-microsoft

Microsoft 365 integration — Outlook email, Teams, SharePoint, OneDrive, Planner via the m365 CLI. Scaffold only, not yet implemented.

## Status

**Scaffold.** Module structure exists but no code, hooks, or skills are implemented. All `provides:` capabilities are `false`.

| Capability | Status | Planned tool |
|-----------|--------|-------------|
| Outlook email | Not started | `m365` CLI |
| Teams chat | Not started | `m365` CLI |
| SharePoint/OneDrive | Not started | `m365` CLI |
| Planner tasks | Not started | `m365` CLI |
| Calendar | Not started | `m365` CLI |

## Layer

**Behaviour** — part of forge-core's three-layer architecture (Identity / Behaviour / Knowledge). No active hooks (`events: []`).

## Layout

```
forge-microsoft/
├── .claude-plugin/plugin.json    # Claude Code plugin registration
├── hooks/
│   └── hooks.json                # Empty — no active hooks
├── skills/                       # Empty — no skills yet
├── module.yaml                   # Module metadata
├── INSTALL.md                    # Installation guide
└── VERIFY.md                     # Post-install verification
```

## Planned tool

[m365 CLI](https://pnp.github.io/cli-microsoft365/) — cross-platform CLI for Microsoft 365. Install via `npm install -g @pnp/cli-microsoft365`. Authentication uses device code flow with an Azure Entra app registration.
