#!/usr/bin/env bash
# Claude Code adapter — generates CLAUDE.md and .claude-plugin/plugin.json.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.
# Discovers skills and commands, writes plugin.json with skill/command arrays.

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

ADAPTER_DIR="$FORGE_ROOT/Adapters/claude-code"
CONTENT_DIR="$(resolve_content_dir)"
BODY="$(assemble_body "$CONTENT_DIR")"
SYSTEM="$(collect_system_defaults)"

# --- Generate CLAUDE.md ---
mkdir -p "$ADAPTER_DIR"
cat > "$ADAPTER_DIR/CLAUDE.md" <<ENDOFFILE
$HEADER

$BODY

$SYSTEM
ENDOFFILE
echo "  wrote claude-code/CLAUDE.md"

# --- Discover skills and commands ---
local_skills=()
while IFS=$'\t' read -r dir name; do
  local_skills+=("$dir")
done < <(discover_skills)

# Deduplicate skill directories (multiple skills per directory)
declare -A seen_dirs
unique_skills=()
for d in "${local_skills[@]}"; do
  if [ -z "${seen_dirs[$d]:-}" ]; then
    seen_dirs[$d]=1
    unique_skills+=("$d")
  fi
done

local_commands=()
while IFS= read -r cmd_dir; do
  local_commands+=("$cmd_dir")
done < <(discover_commands)

# --- Write plugin.json ---
mkdir -p "$FORGE_ROOT/.claude-plugin"
python3 - "$FORGE_ROOT/.claude-plugin/plugin.json" "${unique_skills[@]}" -- "${local_commands[@]}" <<'PYSCRIPT'
import json, sys, os
args = sys.argv[1:]
outpath = args[0]
sep = args.index("--")
skills = args[1:sep]
commands = args[sep+1:]

if os.path.exists(outpath):
    with open(outpath) as f:
        pj = json.load(f)
else:
    pj = {
        "name": "forge-core",
        "description": "Forge Framework — module dispatcher for AI coding tools.",
        "author": {"name": "Martin Zeman"},
        "hooks": "./Core/hooks/hooks.json"
    }

pj["commands"] = commands
pj["skills"] = skills

with open(outpath, 'w') as f:
    json.dump(pj, f, indent=2, ensure_ascii=False)
    f.write('\n')
PYSCRIPT
echo "  wrote .claude-plugin/plugin.json"
