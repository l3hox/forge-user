#!/usr/bin/env bash
# list-skills.sh — Discover and list all skills.
set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:-$(cd "$(dirname "$0")/../.." && pwd)}"
export FORGE_ROOT

# Source common functions
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

total=0
declare -A seen_skills # deduplicate by name

# discover_skills prints "relative_path\tskill_name"
# We process this to get the full path to the SKILL.md and its description.
while IFS=$'\t' read -r rel_dir skill_name; do
  # Deduplicate by skill name
  [ -n "${seen_skills[$skill_name]:-}" ] && continue
  seen_skills[$skill_name]=1

  abs_dir="$FORGE_ROOT/${rel_dir#./}"
  skill_md="$abs_dir/$skill_name/SKILL.md"

  [ ! -f "$skill_md" ] && continue

  # Parse name and description from frontmatter
  name=$(awk '/^---$/{if(n++)exit;next} n && /^name:/{sub(/^name:[[:space:]]*/, ""); print; exit}' "$skill_md" 2>/dev/null || true)
  desc=$(awk '/^---$/{if(n++)exit;next} n && /^description:/{sub(/^description:[[:space:]]*/, ""); gsub(/^["'"'"']|["'"'"']$/, ""); print; exit}' "$skill_md" 2>/dev/null || true)

  # Use directory name if no name: in frontmatter
  [ -z "$name" ] && name="$skill_name"

  # Truncate long descriptions
  if [ ${#desc} -gt 100 ]; then
    desc="${desc:0:97}..."
  fi

  printf '%-24s  %s\n' "$name" "$desc"
  total=$((total + 1))
done < <(discover_skills)

printf '\n%d skills discovered\n' "$total"
