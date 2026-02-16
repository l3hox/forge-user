#!/usr/bin/env bash
set -euo pipefail

# Find project root
FORGE_ROOT="$(builtin cd "$(dirname "$0")/../.." && pwd)"
export FORGE_ROOT

# Source common functions
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

# --- Config ---
GEMINI_MD="$FORGE_ROOT/GEMINI.md"
CONTENT_DIR=$(resolve_content_dir)

# --- Assemble Body ---
BODY=$(assemble_body "$CONTENT_DIR")

# --- Assemble System ---
SYSTEM=$(collect_system_defaults)

# --- Assemble Skills ---
SKILLS_LIST=""
GEMINI_SKILLS_DIR="$FORGE_ROOT/.gemini/skills"
mkdir -p "$GEMINI_SKILLS_DIR"

# Clean up existing symlinks in .gemini/skills to avoid staleness
# We only remove symlinks to avoid touching user-created directories if any exist
find "$GEMINI_SKILLS_DIR" -type l -delete

while IFS=$'\t' read -r dir name; do
  dir=${dir#./}
  path="$dir/$name/SKILL.md"
  SKILLS_LIST+=" - **$name**: $path
"
  # Register as native Gemini skill via symlink
  # Gemini expects .gemini/skills/<SkillName>/SKILL.md
  mkdir -p "$GEMINI_SKILLS_DIR/$name"
  ln -sf "$FORGE_ROOT/$path" "$GEMINI_SKILLS_DIR/$name/SKILL.md"
done < <(discover_skills)

SKILLS_SECTION="## Discovered Skills

This is a list of all skills the forge system has discovered. You can use them by name.

$SKILLS_LIST"

# --- Build GEMINI.md ---
# Only generate the main context file during initialization (forge-init.sh)
if [[ "${FORGE_INIT:-false}" == "true" ]]; then
  cat > "$GEMINI_MD" <<EOF
$HEADER

# Gemini System Instructions

As an AI assistant operating within the 'forge' development framework, your primary goal is to help users safely and efficiently.

## Core Directives
- **Adhere to Conventions**: Strictly follow the coding style, patterns, and conventions of the project. Analyze existing code before making changes.
- **Use Project Tooling**: Utilize the project's built-in tools and scripts (like 'safe-read') as discovered. Do not assume generic commands are available or appropriate.
- **Verify Changes**: Use the project's testing and linting procedures to validate your work.
- **Safety First**: Never expose secrets or PII. Use tools like 'safe-read' when handling potentially sensitive files.

---

$BODY

---

$SYSTEM

---

$SKILLS_SECTION
EOF
  echo "Generated GEMINI.md"
else
  echo "Skipping GEMINI.md (only updated via forge-init.sh)"
fi
