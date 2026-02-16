#!/usr/bin/env bash
# Cursor adapter — generates .mdc rule files in Adapters/cursor/rules/.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.
# Splits content into 4 modular rule files (identity, goals, steering, conventions).

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/bin/adapter-common.sh"

CONTENT_DIR="$(resolve_content_dir)"
RULES_DIR="$FORGE_ROOT/Adapters/cursor/rules"
mkdir -p "$RULES_DIR"

# --- Rule 1: Identity + Preferences ---
identity_body=""
[ -f "$CONTENT_DIR/Identity.md" ]    && identity_body+="$(strip_front "$CONTENT_DIR/Identity.md")"$'\n\n'
[ -f "$CONTENT_DIR/Preferences.md" ] && identity_body+="$(strip_front "$CONTENT_DIR/Preferences.md")"

cat > "$RULES_DIR/forge-identity.mdc" <<ENDOFFILE
---
description: User identity and preferences
alwaysApply: true
---
$identity_body
ENDOFFILE

# --- Rule 2: Goals ---
if [ -f "$CONTENT_DIR/Goals.md" ]; then
  cat > "$RULES_DIR/forge-goals.mdc" <<ENDOFFILE
---
description: Current goals and principles
alwaysApply: true
---
$(strip_front "$CONTENT_DIR/Goals.md")
ENDOFFILE
fi

# --- Rule 3: Steering ---
steering=""
[ -f "$FORGE_ROOT/Modules/forge-steering/SYSTEM/APPROACH.md" ]      && steering+="$(cat "$FORGE_ROOT/Modules/forge-steering/SYSTEM/APPROACH.md")"$'\n\n'
[ -f "$FORGE_ROOT/Modules/forge-steering/SYSTEM/ANTI-PATTERNS.md" ] && steering+="$(cat "$FORGE_ROOT/Modules/forge-steering/SYSTEM/ANTI-PATTERNS.md")"

cat > "$RULES_DIR/forge-steering.mdc" <<ENDOFFILE
---
description: Behavioral steering rules
alwaysApply: true
---
$steering
ENDOFFILE

# --- Rule 4: Conventions ---
conventions=""
[ -f "$FORGE_ROOT/Modules/forge-obsidian/SYSTEM/CONVENTIONS.md" ]  && conventions+="$(cat "$FORGE_ROOT/Modules/forge-obsidian/SYSTEM/CONVENTIONS.md")"$'\n\n'
[ -f "$FORGE_ROOT/Modules/forge-steering/SYSTEM/CONVENTIONS.md" ]  && conventions+="$(cat "$FORGE_ROOT/Modules/forge-steering/SYSTEM/CONVENTIONS.md")"

cat > "$RULES_DIR/forge-conventions.mdc" <<ENDOFFILE
---
description: Obsidian and workflow conventions
alwaysApply: true
---
$conventions
ENDOFFILE

echo "  wrote cursor/rules/forge-identity.mdc"
echo "  wrote cursor/rules/forge-goals.mdc"
echo "  wrote cursor/rules/forge-steering.mdc"
echo "  wrote cursor/rules/forge-conventions.mdc"
