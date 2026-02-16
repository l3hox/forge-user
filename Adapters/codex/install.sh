#!/usr/bin/env bash
# Codex adapter — generates AGENTS.md and syncs Forge skills into ~/.codex/skills.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.
# Discovers skills, creates ~/.codex/skills/<lowercase-hyphen>/SKILL.md symlinks,
# and generates AGENTS.md at project root.

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

ADAPTER_DIR="$FORGE_ROOT/Adapters/codex"
CONTENT_DIR="$(resolve_content_dir)"
BODY="$(assemble_body "$CONTENT_DIR")"
SYSTEM="$(collect_system_defaults)"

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

skill_count=0
skill_catalog=""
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

  desc=$(awk '/^---$/{if(n++)exit;next} n && /^description:/{sub(/^description:[[:space:]]*/, ""); gsub(/^["'"'"']|["'"'"']$/, ""); print; exit}' "$source_skill")
  if [ ${#desc} -gt 80 ]; then
    desc="${desc:0:77}..."
  fi
  skill_catalog+="| \`$codex_name\` | $desc |"$'\n'
  skill_count=$((skill_count + 1))
  installed_count=$((installed_count + 1))
done < <(discover_skills)

echo "  synced $installed_count skills to $CODEX_SKILLS_DIR ($skipped_count skipped)"

# --- Generate AGENTS.md at project root ---
cat > "$FORGE_ROOT/AGENTS.md" <<ENDOFFILE
$HEADER

# Forge Agent

$BODY

$SYSTEM
## Skills

$skill_count skills available via \`/skill-name\`. Run \`/skills\` to list all.

| Skill | Description |
|-------|-------------|
$skill_catalog
## Hooks

This project uses Forge modules dispatched via \`Core/bin/dispatch\`. Available hooks:
- **SessionStart** — loads identity, preferences, goals, conventions, steering
- **PreToolUse** — TLP file access control, journal template building
- **Stop** / **PreCompact** — session reflection enforcement

Set \`FORGE_DISPATCH\` to the path of \`Core/bin/dispatch\` for hook integration.
ENDOFFILE
echo "  wrote AGENTS.md (project root)"

# --- Also keep a copy in Adapters/ for reference ---
mkdir -p "$ADAPTER_DIR"
command cp "$FORGE_ROOT/AGENTS.md" "$ADAPTER_DIR/AGENTS.md"
echo "  wrote codex/AGENTS.md"
