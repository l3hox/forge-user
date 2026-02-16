#!/usr/bin/env bash
# forge-init.sh — Initialize Forge for a platform.
#
# Detects the AI coding tool (or accepts --platform), scaffolds content
# templates, creates config.yaml, and generates platform config.
#
# Usage:
#   bash Core/bin/forge-init.sh                   # auto-detect platform
#   bash Core/bin/forge-init.sh --platform cursor  # explicit platform
#   bash Core/bin/forge-init.sh --external-vault ~/Obsidian/MyVault

set -euo pipefail

FORGE_ROOT="$(builtin cd "$(dirname "$0")/../.." && pwd)"
SCRIPT_DIR="$(builtin cd "$(dirname "$0")" && pwd)"

# --- Defaults ---
PLATFORM=""
EXTERNAL_VAULT=""
CONTENT_DIR=""
FORCE=false

# --- Parse CLI args ---
while [[ $# -gt 0 ]]; do
  case "$1" in
    --platform)        PLATFORM="$2"; shift 2 ;;
    --external-vault)  EXTERNAL_VAULT="$2"; shift 2 ;;
    --force)           FORCE=true; shift ;;
    -h|--help)
      echo "Usage: forge-init [--platform NAME] [--external-vault PATH] [--force]"
      echo ""
      echo "Platforms: claude-code, cursor, copilot, opencode, codex, gemini"
      echo ""
      echo "Options:"
      echo "  --platform NAME        Skip auto-detection, use this platform"
      echo "  --external-vault PATH  Use an existing Obsidian vault for content"
      echo "  --force                Overwrite existing config.yaml"
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      exit 1
      ;;
  esac
done

# --- Platform detection ---
detect_platform() {
  # Check for platform-specific markers in the project directory
  if [[ -d "$FORGE_ROOT/.gemini" ]] || [[ -f "$FORGE_ROOT/GEMINI.md" ]]; then
    echo "gemini"
  elif [[ -d "$FORGE_ROOT/.cursor" ]] || [[ -f "$FORGE_ROOT/.cursorrules" ]]; then
    echo "cursor"
  elif [[ -f "$FORGE_ROOT/.github/copilot-instructions.md" ]]; then
    echo "copilot"
  elif [[ -f "$FORGE_ROOT/opencode.json" ]]; then
    echo "opencode"
  elif [[ -d "$FORGE_ROOT/.codex" ]]; then
    echo "codex"
  elif [[ -d "$FORGE_ROOT/.claude" ]] || [[ -f "$FORGE_ROOT/CLAUDE.md" ]]; then
    echo "claude-code"
  else
    echo ""
  fi
}

if [[ -z "$PLATFORM" ]]; then
  PLATFORM="$(detect_platform)"
  if [[ -n "$PLATFORM" ]]; then
    echo "Detected platform: $PLATFORM"
  else
    echo "Could not auto-detect platform."
    echo "Supported platforms: claude-code, cursor, copilot, opencode, codex, gemini"
    echo "Run with --platform NAME to specify."
    exit 1
  fi
fi

# Validate platform
case "$PLATFORM" in
  claude-code|cursor|copilot|opencode|codex|gemini) ;;
  *)
    echo "Error: Unknown platform '$PLATFORM'. Supported: claude-code, cursor, copilot, opencode, codex, gemini" >&2
    exit 1
    ;;
esac

# --- Check for existing config ---
CONFIG_FILE="$FORGE_ROOT/config.yaml"

if [[ -f "$CONFIG_FILE" ]] && [[ "$FORCE" != true ]]; then
  echo "config.yaml already exists. Use --force to overwrite, or run 'forge update' instead."
  exit 1
fi

# --- Scaffold content templates ---
SCAFFOLD_SRC="$FORGE_ROOT/Modules/forge-avatar/scaffold"

if [[ -n "$EXTERNAL_VAULT" ]]; then
  # External vault mode — skip scaffolding
  if [[ ! -d "$EXTERNAL_VAULT" ]]; then
    echo "Error: External vault path does not exist: $EXTERNAL_VAULT" >&2
    exit 1
  fi
  CONTENT_DIR="$EXTERNAL_VAULT"
  echo "Using external vault: $EXTERNAL_VAULT"
else
  # Scaffold content into Orchestration/ (default location)
  CONTENT_DIR="$FORGE_ROOT/Orchestration"
  echo "Scaffolding content templates..."

  mkdir -p "$CONTENT_DIR"
  mkdir -p "$CONTENT_DIR/Agents"
  mkdir -p "$CONTENT_DIR/Memory/Imperatives"
  mkdir -p "$CONTENT_DIR/Memory/Insights"
  mkdir -p "$CONTENT_DIR/Memory/Ideas"
  mkdir -p "$CONTENT_DIR/Patterns"
  mkdir -p "$CONTENT_DIR/Templates"

  # Copy scaffold files (skip existing)
  scaffolded=0
  skipped=0
  while IFS= read -r src; do
    # Get relative path from scaffold root
    rel="${src#$SCAFFOLD_SRC/}"
    dst="$CONTENT_DIR/$rel"

    if [[ -d "$src" ]]; then
      mkdir -p "$dst"
    elif [[ -f "$dst" ]]; then
      skipped=$((skipped + 1))
    else
      mkdir -p "$(dirname "$dst")"
      command cp "$src" "$dst"
      scaffolded=$((scaffolded + 1))
    fi
  done < <(find "$SCAFFOLD_SRC" -type f -o -type d | sort)

  echo "  $scaffolded files scaffolded, $skipped already existed (skipped)"
fi

# --- Create config.yaml ---
# Resolve content_path and user.root relative to FORGE_ROOT
rel_content=""
user_root=""
if [[ -n "$EXTERNAL_VAULT" ]]; then
  user_root="$EXTERNAL_VAULT"
else
  rel_content="${CONTENT_DIR#$FORGE_ROOT/}"
fi

cat > "$CONFIG_FILE" <<EOF
# config.yaml — local override for defaults.yaml (gitignored)
# Created by forge init. Regenerate configs: bash Core/bin/forge-update.sh

platform: $PLATFORM
content_path: "$rel_content"
external_vault: "$EXTERNAL_VAULT"

# Vault path (overrides defaults.yaml user.root)
user:
  root: "$user_root"
EOF

echo "Created config.yaml (platform: $PLATFORM)"

# --- Generate platform config ---
echo ""
FORGE_INIT=true bash "$SCRIPT_DIR/forge-update.sh" --config "$CONFIG_FILE"

# --- Platform-specific setup instructions ---
echo ""
echo "=== Setup Complete ==="
echo ""
case "$PLATFORM" in
  claude-code)
    echo "Generated: Adapters/claude-code/CLAUDE.md"
    echo ""
    echo "Next steps:"
    echo "  1. Edit Orchestration/Identity.md with your info"
    echo "  2. Edit Orchestration/Preferences.md with your style"
    echo "  3. Edit Orchestration/Goals.md with your objectives"
    echo "  4. Run 'bash Core/bin/forge-update.sh' to regenerate"
    echo "  5. Copy Adapters/claude-code/CLAUDE.md to your projects"
    ;;
  cursor)
    echo "Generated: Adapters/cursor/rules/*.mdc"
    echo ""
    echo "Next steps:"
    echo "  1. Edit Orchestration/Identity.md, Preferences.md, Goals.md"
    echo "  2. Run 'bash Core/bin/forge-update.sh' to regenerate"
    echo "  3. Copy Adapters/cursor/rules/*.mdc into your project's .cursor/rules/"
    ;;
  copilot)
    echo "Generated: Adapters/copilot/copilot-instructions.md"
    echo ""
    echo "Next steps:"
    echo "  1. Edit Orchestration/Identity.md, Preferences.md, Goals.md"
    echo "  2. Run 'bash Core/bin/forge-update.sh' to regenerate"
    echo "  3. Copy to .github/copilot-instructions.md in your projects"
    ;;
  opencode)
    echo "Generated: Adapters/opencode/AGENTS.md"
    echo ""
    echo "Next steps:"
    echo "  1. Edit Orchestration/Identity.md, Preferences.md, Goals.md"
    echo "  2. Run 'bash Core/bin/forge-update.sh' to regenerate"
    echo "  3. Copy Adapters/opencode/AGENTS.md to your project root"
    ;;
  codex)
    echo "Generated: Adapters/codex/AGENTS.md"
    echo ""
    echo "Next steps:"
    echo "  1. Edit Orchestration/Identity.md, Preferences.md, Goals.md"
    echo "  2. Run 'bash Core/bin/forge-update.sh' to regenerate"
    echo "  3. Restart Codex to pick up \$CODEX_HOME/skills updates (default: ~/.codex/skills)"
    ;;
  gemini)
    echo "Generated: GEMINI.md"
    echo ""
    echo "Next steps:"
    echo "  1. Edit Orchestration/Identity.md, Preferences.md, Goals.md"
    echo "  2. Restart Gemini session to pick up context changes"
    echo "  3. Note: GEMINI.md is only regenerated by '/init'. Regular updates only refresh skills."
    ;;
esac
