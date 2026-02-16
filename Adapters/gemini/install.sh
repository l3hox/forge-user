#!/usr/bin/env bash
set -euo pipefail

# Find project root
FORGE_ROOT="$(builtin cd "$(dirname "$0")/../.." && pwd)"
export FORGE_ROOT

# Source common functions
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

# --- Assemble Skills ---
GEMINI_SKILLS_DIR="$FORGE_ROOT/.gemini/skills"
mkdir -p "$GEMINI_SKILLS_DIR"

# Clean up existing symlinks in .gemini/skills to avoid staleness
# We only remove symlinks to avoid touching user-created directories if any exist
find "$GEMINI_SKILLS_DIR" -type l -delete

while IFS=$'\t' read -r dir name; do
  dir=${dir#./}
  path="$dir/$name/SKILL.md"
  # Register as native Gemini skill via symlink
  # Gemini expects .gemini/skills/<SkillName>/SKILL.md
  mkdir -p "$GEMINI_SKILLS_DIR/$name"
  ln -sf "$FORGE_ROOT/$path" "$GEMINI_SKILLS_DIR/$name/SKILL.md"
done < <(discover_skills)

echo "Registered skills with Gemini CLI (.gemini/skills/)"
