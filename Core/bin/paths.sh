#!/usr/bin/env bash
# paths.sh — resolve Forge root/user paths and shared command paths.
#
# Usage:
#   eval "$(bash Core/bin/paths.sh)"
#   bash Core/bin/paths.sh

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:-$(builtin cd "$(dirname "$0")/../.." && pwd)}"
YAML="${YAML:-$FORGE_ROOT/Core/bin/yaml}"
CONFIG_FILE="${CONFIG_FILE:-$FORGE_ROOT/config.yaml}"
DEFAULTS_FILE="$FORGE_ROOT/defaults.yaml"

get_nested() {
  local file="$1"
  shift
  [ -f "$file" ] || return 0
  "$YAML" nested "$file" "$@" 2>/dev/null || true
}

get_shared() {
  local key1="$1" key2="${2:-}" file val
  for file in "$CONFIG_FILE" "$DEFAULTS_FILE"; do
    [ -f "$file" ] || continue
    if [ -n "$key2" ]; then
      # yaml "nested" resolves two levels; third-level values are emitted as Mapping {...}.
      val=$(get_nested "$file" shared "$key1")
      val=$(printf '%s\n' "$val" | sed -n "s/.*\"$key2\": String(\"\\([^\"]*\\)\").*/\\1/p")
    else
      val=$(get_nested "$file" shared "$key1")
    fi
    [ -n "$val" ] && { printf '%s\n' "$val"; return 0; }
  done
  return 0
}

resolve_user_root() {
  if [ -n "${FORGE_USER_ROOT:-}" ]; then
    printf '%s\n' "$FORGE_USER_ROOT"
    return
  fi

  local user_root_rel
  user_root_rel=$(get_nested "$CONFIG_FILE" user root)
  [ -z "$user_root_rel" ] && user_root_rel=$(get_nested "$DEFAULTS_FILE" user root)

  if [ -z "$user_root_rel" ]; then
    printf '%s\n' "$FORGE_ROOT"
  elif [[ "$user_root_rel" = /* ]]; then
    printf '%s\n' "$user_root_rel"
  else
    printf '%s\n' "$FORGE_ROOT/$user_root_rel"
  fi
}

resolve_user_path() {
  local rel="$1"
  if [[ "$rel" = /* ]]; then
    printf '%s\n' "$rel"
  else
    printf '%s\n' "$FORGE_USER_ROOT/$rel"
  fi
}

resolve_project_path() {
  local rel="$1"
  if [[ "$rel" = /* ]]; then
    printf '%s\n' "$rel"
  else
    printf '%s\n' "$FORGE_ROOT/$rel"
  fi
}

FORGE_USER_ROOT="$(resolve_user_root)"
FORGE_PLUGIN_ROOT="${FORGE_PLUGIN_ROOT:-${CLAUDE_PLUGIN_ROOT:-$FORGE_ROOT}}"

SAFE_READ_REL="$(get_shared commands safe_read)"
SAFE_WRITE_REL="$(get_shared commands safe_write)"
JOURNAL_DAILY_PATTERN="$(get_shared journal daily)"
BACKLOG_REL="$(get_shared backlog)"
MEMORY_IMPERATIVES_REL="$(get_shared memory imperatives)"
MEMORY_INSIGHTS_REL="$(get_shared memory insights)"
MEMORY_IDEAS_REL="$(get_shared memory ideas)"

SAFE_READ_REL="${SAFE_READ_REL:-Modules/forge-tlp/bin/safe-read}"
SAFE_WRITE_REL="${SAFE_WRITE_REL:-Modules/forge-tlp/bin/safe-write}"
JOURNAL_DAILY_PATTERN="${JOURNAL_DAILY_PATTERN:-Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md}"
BACKLOG_REL="${BACKLOG_REL:-Orchestration/Backlog.md}"
MEMORY_IMPERATIVES_REL="${MEMORY_IMPERATIVES_REL:-Orchestration/Memory/Imperatives}"
MEMORY_INSIGHTS_REL="${MEMORY_INSIGHTS_REL:-Orchestration/Memory/Insights}"
MEMORY_IDEAS_REL="${MEMORY_IDEAS_REL:-Orchestration/Memory/Ideas}"

SAFE_READ_CMD="$(resolve_project_path "$SAFE_READ_REL")"
SAFE_WRITE_CMD="$(resolve_project_path "$SAFE_WRITE_REL")"
BACKLOG_PATH="$(resolve_user_path "$BACKLOG_REL")"
MEMORY_IMPERATIVES="$(resolve_user_path "$MEMORY_IMPERATIVES_REL")"
MEMORY_INSIGHTS="$(resolve_user_path "$MEMORY_INSIGHTS_REL")"
MEMORY_IDEAS="$(resolve_user_path "$MEMORY_IDEAS_REL")"
JOURNAL_DAILY_PATH="$(resolve_user_path "$JOURNAL_DAILY_PATTERN")"

print_kv() {
  local k="$1" v="$2"
  printf '%s=%q\n' "$k" "$v"
}

print_kv FORGE_ROOT "$FORGE_ROOT"
print_kv FORGE_USER_ROOT "$FORGE_USER_ROOT"
print_kv FORGE_PLUGIN_ROOT "$FORGE_PLUGIN_ROOT"
print_kv CLAUDE_PLUGIN_ROOT "$FORGE_PLUGIN_ROOT"
print_kv SAFE_READ_CMD "$SAFE_READ_CMD"
print_kv SAFE_WRITE_CMD "$SAFE_WRITE_CMD"
print_kv safe_read_command "$SAFE_READ_CMD"
print_kv safe_write_command "$SAFE_WRITE_CMD"
print_kv MEMORY_IMPERATIVES "$MEMORY_IMPERATIVES"
print_kv MEMORY_INSIGHTS "$MEMORY_INSIGHTS"
print_kv MEMORY_IDEAS "$MEMORY_IDEAS"
print_kv JOURNAL_DAILY_PATTERN "$JOURNAL_DAILY_PATTERN"
print_kv JOURNAL_DAILY_PATH "$JOURNAL_DAILY_PATH"
print_kv BACKLOG_PATH "$BACKLOG_PATH"
