# forge-proton — Installation

> **For AI agents**: This module is a scaffold — Proton integration is not yet implemented.

## As part of forge-core (submodule)

Already included in `defaults.yaml`. No build step required.

```yaml
modules:
  - forge-proton    # Platform — Proton Mail via himalaya (placeholder)
```

## Planned capabilities

| Service | Status |
|---------|--------|
| Proton Mail | Not implemented (himalaya IMAP bridge) |
| Proton Calendar | Not implemented |
| Proton Drive | Not implemented |

## Dependencies (when implemented)

| Dependency | Required | Install |
|-----------|----------|---------|
| himalaya | Yes | `brew install himalaya` |
| Proton Mail Bridge | Yes | Desktop app for IMAP access |

`himalaya` is a multi-account email CLI that connects to Proton Mail via the Proton Mail Bridge IMAP interface.

## Verify

See [VERIFY.md](VERIFY.md) for the post-installation checklist.
