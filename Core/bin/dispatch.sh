#!/usr/bin/env bash
# Forge Core — universal hook dispatcher.
# Called by hooks.json for all Claude Code hook events.
# Dispatches to enabled modules listed in forge.yaml.
#
# Usage: dispatch.sh <EventName>
# Stdin: JSON payload from Claude Code
# Stdout: Combined module output (context injection)
# Exit: 0 = allow, 2 = block (gate mode)
set -euo pipefail

FORGE_ROOT="${CLAUDE_PLUGIN_ROOT:-$(builtin cd "$(dirname "$0")/../.." && pwd)}"
MODULE_BASE="$FORGE_ROOT/Modules"
HOOK_EVENT="${1:?Usage: dispatch.sh <EventName>}"

# --- Map event name to hook script filename ---
hook_filename() {
  case "$1" in
    SessionStart)       echo "session-start.sh" ;;
    PreToolUse)         echo "pre-tool-use.sh" ;;
    PostToolUse)        echo "post-tool-use.sh" ;;
    UserPromptSubmit)   echo "user-prompt-submit.sh" ;;
    Stop)               echo "stop.sh" ;;
    SubagentStop)       echo "subagent-stop.sh" ;;
    PreCompact)         echo "pre-compact.sh" ;;
    SessionEnd)         echo "session-end.sh" ;;
    Notification)       echo "notification.sh" ;;
    *)                  echo "" ;;
  esac
}

HOOK_FILE="$(hook_filename "$HOOK_EVENT")"
[ -z "$HOOK_FILE" ] && exit 0

# --- Read enabled modules from forge.yaml ---
MODULES=()
if [ -f "$FORGE_ROOT/forge.yaml" ]; then
  while IFS= read -r line; do
    mod=$(echo "$line" | sed 's/^[[:space:]]*-[[:space:]]*//' | sed 's/[[:space:]]*#.*$//' | sed 's/^["'"'"']//;s/["'"'"']$//')
    [ -n "$mod" ] && MODULES+=("$mod")
  done < <(grep -A 100 '^modules:' "$FORGE_ROOT/forge.yaml" | tail -n +2 | grep '^[[:space:]]*-' || true)
fi

[ ${#MODULES[@]} -eq 0 ] && exit 0

# --- Source parser for Tier 1 metadata checks ---
# shellcheck source=parser.sh
source "$FORGE_ROOT/Core/lib/parser.sh"

# _resolve_module_config MOD
# Returns config.yaml if it exists, else defaults.yaml, else "".
_resolve_module_config() {
  local mod_dir="$MODULE_BASE/$1"
  if [ -f "$mod_dir/config.yaml" ]; then
    echo "$mod_dir/config.yaml"
  elif [ -f "$mod_dir/defaults.yaml" ]; then
    echo "$mod_dir/defaults.yaml"
  fi
}

# module_handles_event MOD EVENT
# Check if a module handles the given event.
# Priority: config.yaml/defaults.yaml events → module.yaml events → hook file existence.
module_handles_event() {
  local mod="$1" event="$2"

  # Tier 0: config override (config.yaml → defaults.yaml)
  # If config has an events: key at all, it's authoritative — even if empty.
  # events: [] means "no events" (explicit disable), not "fall through."
  local config
  config=$(_resolve_module_config "$mod")
  if [ -n "$config" ] && grep -q '^events:' "$config"; then
    local config_events
    config_events=$(parse_yaml_list "$config" "events")
    [ -n "$config_events" ] && echo "$config_events" | grep -qx "$event" && return 0
    return 1
  fi

  # Tier 1: module.yaml events field
  local module_yaml="$MODULE_BASE/$mod/module.yaml"
  if [ -f "$module_yaml" ]; then
    local events
    events=$(parse_yaml_list "$module_yaml" "events")
    if [ -n "$events" ]; then
      echo "$events" | grep -qx "$event" && return 0
      return 1
    fi
  fi

  # Fallback: check hook file existence
  [ -f "$MODULE_BASE/$mod/hooks/$HOOK_FILE" ]
}

# --- Fast exit: check if any module handles this event ---
HAS_HANDLER=false
for mod in "${MODULES[@]}"; do
  if module_handles_event "$mod" "$HOOK_EVENT"; then
    HAS_HANDLER=true
    break
  fi
done
"$HAS_HANDLER" || exit 0

# --- Classify output mode ---
case "$HOOK_EVENT" in
  SessionStart|PreCompact)
    OUTPUT_MODE="concatenate"
    ;;
  PreToolUse|Stop|SubagentStop)
    OUTPUT_MODE="gate"
    ;;
  *)
    OUTPUT_MODE="passive"
    ;;
esac

# --- Capture stdin once (JSON payload) ---
STDIN_DATA="$(cat)"

# --- Dispatch to each module ---
COMBINED_OUTPUT=""

for mod in "${MODULES[@]}"; do
  HOOK_SCRIPT="$MODULE_BASE/$mod/hooks/$HOOK_FILE"
  # Tier 1 metadata check + hook file existence
  module_handles_event "$mod" "$HOOK_EVENT" || continue
  [ -f "$HOOK_SCRIPT" ] || continue

  export FORGE_MODULE_ROOT="$MODULE_BASE/$mod"
  export FORGE_ROOT
  export FORGE_LIB="$FORGE_ROOT/Core/lib"

  MODULE_OUTPUT=""
  MODULE_EXIT=0
  MODULE_OUTPUT=$(printf '%s' "$STDIN_DATA" | bash "$HOOK_SCRIPT" 2>/dev/null) || MODULE_EXIT=$?

  case "$OUTPUT_MODE" in
    concatenate)
      [ -n "$MODULE_OUTPUT" ] && COMBINED_OUTPUT+="$MODULE_OUTPUT"$'\n'
      ;;
    gate)
      if [ "$MODULE_EXIT" -eq 2 ]; then
        [ -n "$MODULE_OUTPUT" ] && printf '%s\n' "$MODULE_OUTPUT"
        exit 2
      fi
      [ -n "$MODULE_OUTPUT" ] && COMBINED_OUTPUT+="$MODULE_OUTPUT"$'\n'
      ;;
    passive)
      : # Best-effort, ignore output and errors
      ;;
  esac
done

[ -n "$COMBINED_OUTPUT" ] && printf '%s' "$COMBINED_OUTPUT"
exit 0
