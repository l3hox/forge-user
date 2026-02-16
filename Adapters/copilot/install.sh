#!/usr/bin/env bash
# Copilot adapter — generates copilot-instructions.md.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

ADAPTER_DIR="$FORGE_ROOT/Adapters/copilot"
CONTENT_DIR="$(resolve_content_dir)"
BODY="$(assemble_body "$CONTENT_DIR")"
SYSTEM="$(collect_system_defaults)"

mkdir -p "$ADAPTER_DIR"
cat > "$ADAPTER_DIR/copilot-instructions.md" <<ENDOFFILE
$HEADER

$BODY

$SYSTEM
ENDOFFILE
echo "  wrote copilot/copilot-instructions.md"
