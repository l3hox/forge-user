# forge-proton — Verification

> **For AI agents**: This module is a scaffold. Verification is minimal.

## Structure check

```bash
test -f Modules/forge-proton/module.yaml && echo "module.yaml present"
test -f Modules/forge-proton/hooks/hooks.json && echo "hooks.json present"
```

## Dependencies (when active)

```bash
command -v himalaya && echo "himalaya available" || echo "MISSING: brew install himalaya"
```

## Expected results

- Module directory exists with `module.yaml` and `hooks/hooks.json`
- No active hooks (hooks.json is empty)
- `himalaya` installed and configured with Proton Mail Bridge (when ready to use)
