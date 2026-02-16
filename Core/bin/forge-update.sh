#!/usr/bin/env bash
# forge-update.sh — Dispatch to platform adapter install scripts.
#
# Reads config.yaml for platform, then runs Adapters/{platform}/install.sh.
# Each adapter owns its own generation logic; shared functions live in
# Core/lib/adapter-common.sh.
#
# Usage:
#   bash Core/bin/forge-update.sh              # use config.yaml platform
#   bash Core/bin/forge-update.sh --platform X  # override platform
#   bash Core/bin/forge-update.sh --platform all # run all adapters

set -euo pipefail

FORGE_ROOT="$(builtin cd "$(dirname "$0")/../.." && pwd)"
export FORGE_ROOT

YAML="$FORGE_ROOT/Core/bin/yaml"
PLATFORM=""
CONFIG_FILE="$FORGE_ROOT/config.yaml"

# --- Parse CLI args ---
while [[ $# -gt 0 ]]; do
  case "$1" in
    --platform)  PLATFORM="$2"; shift 2 ;;
    --config)    CONFIG_FILE="$2"; shift 2 ;;
    *)           echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

# --- Read platform from config ---
if [[ -z "$PLATFORM" ]] && [[ -f "$CONFIG_FILE" ]]; then
  PLATFORM=$("$YAML" value "$CONFIG_FILE" platform)
fi

if [[ -z "$PLATFORM" ]]; then
  echo "Error: No platform specified. Run 'bash Core/bin/forge-init.sh' or pass --platform." >&2
  exit 1
fi

export CONFIG_FILE

# --- Run adapter install script(s) ---
ADAPTERS_DIR="$FORGE_ROOT/Adapters"
SUPPORTED="claude-code cursor copilot opencode codex gemini"

run_adapter() {
  local platform="$1"
  local script="$ADAPTERS_DIR/$platform/install.sh"
  if [[ ! -f "$script" ]]; then
    echo "Error: No adapter found at $script" >&2
    return 1
  fi
  echo "Updating adapter: $platform"
  bash "$script"
}

case "$PLATFORM" in
  claude-code|cursor|copilot|opencode|codex|gemini)
    run_adapter "$PLATFORM"
    ;;
  all)
    for p in $SUPPORTED; do
      if [[ -f "$ADAPTERS_DIR/$p/install.sh" ]]; then
        run_adapter "$p"
      fi
    done
    ;;
  *)
    echo "Error: Unknown platform '$PLATFORM'. Supported: $SUPPORTED all" >&2
    exit 1
    ;;
esac

echo "Done."
