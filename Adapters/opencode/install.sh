#!/usr/bin/env bash
# OpenCode adapter — generates .opencode/skills/ symlinks.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.
# Discovers skills and creates .opencode/skills/<lowercase-hyphen>/SKILL.md symlinks.

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

ADAPTER_DIR="$FORGE_ROOT/Adapters/opencode"

# --- PascalCase to lowercase-hyphenated ---
# DailyPlan → daily-plan, ObsidianConventions → obsidian-conventions
to_opencode_name() {
  # PascalCase → lowercase-hyphenated (portable, no GNU sed)
  # DailyPlan → daily-plan, TLP → tlp, ObsidianBase → obsidian-base
  python3 -c "
import re, sys
name = sys.argv[1]
# Handle transitions: lowercase→uppercase and acronym→word boundary
result = re.sub(r'([a-z])([A-Z])', r'\1-\2', name)
result = re.sub(r'([A-Z]+)([A-Z][a-z])', r'\1-\2', result)
print(result.lower())
" "$1"
}

# --- Create .opencode/skills/ symlinks ---
OPENCODE_DIR="$FORGE_ROOT/.opencode"
SKILLS_DIR="$OPENCODE_DIR/skills"

# Clean previous generated skills
if [ -d "$SKILLS_DIR" ]; then
  command rm -rf "$SKILLS_DIR"
fi
mkdir -p "$SKILLS_DIR"

skill_count=0

while IFS=$'\t' read -r rel_dir skill_name; do
  oc_name=$(to_opencode_name "$skill_name")
  target_dir="$SKILLS_DIR/$oc_name"
  mkdir -p "$target_dir"

  # Source SKILL.md (absolute path)
  source_skill="$FORGE_ROOT/${rel_dir#./}/$skill_name/SKILL.md"

  # Create relative symlink
  # From .opencode/skills/<name>/SKILL.md → ../../../<rel_dir>/<SkillName>/SKILL.md
  local_rel=$(python3 -c "import os.path; print(os.path.relpath('$source_skill', '$target_dir'))")
  ln -sf "$local_rel" "$target_dir/SKILL.md"

  # Also symlink any companion files (operations, Hook.md, etc.)
  for companion in "$FORGE_ROOT/${rel_dir#./}/$skill_name"/*; do
    [ -f "$companion" ] || continue
    [ "$(basename "$companion")" = "SKILL.md" ] && continue
    comp_rel=$(python3 -c "import os.path; print(os.path.relpath('$companion', '$target_dir'))")
    ln -sf "$comp_rel" "$target_dir/$(basename "$companion")"
  done

  skill_count=$((skill_count + 1))
done < <(discover_skills)

echo "  symlinked $skill_count skills to .opencode/skills/"
