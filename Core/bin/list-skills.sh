#!/usr/bin/env bash
# list-skills.sh — Discover and list all Claude Code skills from plugin.json.
# Reads the skills array, scans each directory for SkillName/SKILL.md,
# and prints name + description for each discovered skill.
set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:-$(builtin cd "$(dirname "$0")/../.." && pwd)}"
PLUGIN_JSON="$FORGE_ROOT/.claude-plugin/plugin.json"

[ -f "$PLUGIN_JSON" ] || { echo "No plugin.json found at $PLUGIN_JSON" >&2; exit 1; }

# Extract skills array from plugin.json
skill_dirs=$(python3 -c "
import json
pj = json.load(open('$PLUGIN_JSON'))
for s in pj.get('skills', []):
    print(s)
")

total=0

while IFS= read -r rel_dir; do
  [ -z "$rel_dir" ] && continue
  abs_dir="$FORGE_ROOT/$rel_dir"
  [ -d "$abs_dir" ] || continue

  for skill_md in "$abs_dir"/*/SKILL.md; do
    [ -f "$skill_md" ] || continue
    skill_name=$(basename "$(dirname "$skill_md")")

    # Parse name and description from frontmatter
    name=$(awk '/^---$/{if(n++)exit;next} n && /^name:/{sub(/^name:[[:space:]]*/, ""); print; exit}' "$skill_md")
    desc=$(awk '/^---$/{if(n++)exit;next} n && /^description:/{sub(/^description:[[:space:]]*/, ""); gsub(/^["'"'"']|["'"'"']$/, ""); print; exit}' "$skill_md")

    # Use directory name if no name: in frontmatter
    [ -z "$name" ] && name="$skill_name"

    # Truncate long descriptions
    if [ ${#desc} -gt 100 ]; then
      desc="${desc:0:97}..."
    fi

    printf '%-24s  %s\n' "$name" "$desc"
    total=$((total + 1))
  done
done <<< "$skill_dirs"

printf '\n%d skills discovered from %s\n' "$total" "$PLUGIN_JSON"
