# forge-core

Shared build utilities for Forge Framework plugins.

## Installation

```bash
claude plugin install forge-core
```

Or clone into your `Plugins/` directory.

## Library: ensure-built

Lazy Rust compilation — builds on first invocation if the binary is missing.

```bash
PLUGIN_ROOT="/path/to/my-plugin"
BIN_DIR="$PLUGIN_ROOT/target/release"
source "$PROJECT_ROOT/Plugins/forge-core/lib/ensure-built.sh"

ensure_built "my-binary"
# Binary is now at $BIN_DIR/my-binary
```

The error message automatically derives the plugin name from `PLUGIN_ROOT`.
