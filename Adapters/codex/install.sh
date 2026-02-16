#!/usr/bin/env bash
# Codex adapter — syncs Forge skills into ~/.codex/skills.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.
# Discovers skills and creates ~/.codex/skills/<lowercase-hyphen>/SKILL.md symlinks.

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

ADAPTER_DIR="$FORGE_ROOT/Adapters/codex"

# --- PascalCase to lowercase-hyphenated ---
# DailyPlan -> daily-plan, ObsidianConventions -> obsidian-conventions
to_codex_name() {
  python3 -c "
import re, sys
name = sys.argv[1]
result = re.sub(r'([a-z])([A-Z])', r'\1-\2', name)
result = re.sub(r'([A-Z]+)([A-Z][a-z])', r'\1-\2', result)
print(result.lower())
" "$1"
}

# --- Sync skills into ~/.codex/skills ---
CODEX_HOME="${CODEX_HOME:-$HOME/.codex}"
CODEX_SKILLS_DIR="$CODEX_HOME/skills"
MANAGED_MARKER=".forge-source"
mkdir -p "$CODEX_SKILLS_DIR"

installed_count=0
skipped_count=0

while IFS=$'\t' read -r rel_dir skill_name; do
  codex_name=$(to_codex_name "$skill_name")
  target_dir="$CODEX_SKILLS_DIR/$codex_name"
  source_dir="$FORGE_ROOT/${rel_dir#./}/$skill_name"
  source_skill="$source_dir/SKILL.md"

  # Only manage directories previously created by this adapter.
  if [ -e "$target_dir" ] && [ ! -f "$target_dir/$MANAGED_MARKER" ]; then
    echo "  skip codex skill '$codex_name' (existing unmanaged directory)"
    skipped_count=$((skipped_count + 1))
    continue
  fi

  mkdir -p "$target_dir"
  printf '%s\n' "$FORGE_ROOT" > "$target_dir/$MANAGED_MARKER"

  # Remove managed symlinks so deleted source companions do not leave stale links.
  while IFS= read -r existing_link; do
    command rm -f "$existing_link"
  done < <(find "$target_dir" -mindepth 1 -maxdepth 1 -type l)

  # Symlink SKILL.md and companion files from source skill directory.
  local_rel=$(python3 -c "import os.path; print(os.path.relpath('$source_skill', '$target_dir'))")
  ln -sf "$local_rel" "$target_dir/SKILL.md"
  for companion in "$source_dir"/*; do
    [ -f "$companion" ] || continue
    [ "$(basename "$companion")" = "SKILL.md" ] && continue
    [ "$(basename "$companion")" = "$MANAGED_MARKER" ] && continue
    comp_rel=$(python3 -c "import os.path; print(os.path.relpath('$companion', '$target_dir'))")
    ln -sf "$comp_rel" "$target_dir/$(basename "$companion")"
  done

  installed_count=$((installed_count + 1))
done < <(discover_skills)

echo "  synced $installed_count skills to $CODEX_SKILLS_DIR ($skipped_count skipped)"

# --- Clean legacy Forge-managed Codex hook block (if present) ---
CODEX_CONFIG="$CODEX_HOME/config.toml"
MANAGED_BEGIN="# BEGIN FORGE MANAGED HOOKS"
MANAGED_END="# END FORGE MANAGED HOOKS"
mkdir -p "$CODEX_HOME"
[ -f "$CODEX_CONFIG" ] || : > "$CODEX_CONFIG"

# Remove previously managed block (if present), preserving all other user config.
_codex_tmp="$(mktemp)"
awk -v begin="$MANAGED_BEGIN" -v end="$MANAGED_END" '
$0 == begin {skip = 1; next}
$0 == end {skip = 0; next}
!skip {print}
' "$CODEX_CONFIG" > "$_codex_tmp"
command mv "$_codex_tmp" "$CODEX_CONFIG"
echo "  cleaned legacy Forge hook block in $CODEX_CONFIG (if present)"
