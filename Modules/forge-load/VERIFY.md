# forge-load — Verification

## Quick check

```bash
source Modules/forge-load/src/load.sh && echo "load.sh sources cleanly"
type load_context && echo "load_context available"
type transform_front && echo "transform_front available"
type strip_front && echo "strip_front available"
```

## Full test

```bash
bash Core/test.sh  # load.sh tests are in the Core test suite
```

## Expected results

- All load.sh functions available after sourcing
- Convention mode: auto-discovers skills/*/SKILL.md when no config file present
- Config mode: reads system/user paths and metadata mapping from config
- --index-only: emits metadata without body content
