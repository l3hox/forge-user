#!/usr/bin/env bash
# adapter-common.sh — shared functions for platform adapter install scripts.
# Source this file; do not execute directly.
#
# Requires:
#   FORGE_ROOT  — project root (directory containing defaults.yaml)
#   YAML        — path to the yaml CLI binary
#
# Provides:
#   resolve_content_dir()       — resolve vault content source directory
#   assemble_body()             — assemble identity body from content files
#   collect_system_defaults()   — collect SYSTEM markdown from modules
#   discover_skills()           — emit "rel_dir\tskill_name" lines for all skills
#   discover_commands()         — emit module command directory paths

: "${FORGE_ROOT:?adapter-common.sh: FORGE_ROOT must be set before sourcing}"

YAML="${YAML:-$FORGE_ROOT/Core/bin/yaml}"
# strip_front: remove YAML frontmatter and first H1 from a markdown file
strip_front() { strip-front "$1"; }

# --- Config ---
_CONFIG_FILE="${CONFIG_FILE:-$FORGE_ROOT/config.yaml}"
_DEFAULTS_FILE="$FORGE_ROOT/defaults.yaml"

_read_config_value() {
  local key="$1" default="${2:-}"
  if [ -f "$_CONFIG_FILE" ]; then
    local val
    val=$("$YAML" value "$_CONFIG_FILE" "$key" 2>/dev/null)
    [ -n "$val" ] && { echo "$val"; return; }
  fi
  echo "$default"
}

# --- Content resolution ---

resolve_content_dir() {
  local external_vault content_path
  external_vault=$(_read_config_value external_vault)
  content_path=$(_read_config_value content_path)

  if [ -n "$external_vault" ] && [ -d "$external_vault" ]; then
    echo "$external_vault"
  elif [ -n "$content_path" ] && [ -d "$FORGE_ROOT/$content_path" ]; then
    echo "$FORGE_ROOT/$content_path"
  else
    echo "$FORGE_ROOT/Modules/forge-avatar/scaffold"
  fi
}

# --- Body assembly ---

assemble_body() {
  local dir="$1"
  local body=""

  for file in Identity Preferences Goals; do
    local path="$dir/$file.md"
    if [ -f "$path" ]; then
      body+="## $file"$'\n'
      body+="$(strip_front "$path")"$'\n\n'
    fi
  done

  # Append agent summaries if present
  if [ -d "$dir/Agents" ]; then
    local agent_list=""
    for f in "$dir/Agents"/*.md; do
      [[ "$(basename "$f")" == "_Template.md" ]] && continue
      [ -f "$f" ] || continue
      local name desc
      name=$(awk '
        /^---$/ && !started { started=1; skip=1; next }
        /^---$/ && skip     { skip=0; next }
        skip                { next }
        /^# / { sub(/^# /, ""); print; exit }
      ' "$f")
      desc=$(awk '
        /^---$/ && !started { started=1; skip=1; next }
        /^---$/ && skip     { skip=0; next }
        skip                { next }
        /^> / { sub(/^> /, ""); print; exit }
      ' "$f")
      agent_list+="- **$name**: $desc"$'\n'
    done
    if [ -n "$agent_list" ]; then
      body+="## Available Agents"$'\n'
      body+="$agent_list"$'\n'
    fi
  fi

  printf '%s' "$body"
}

# --- System defaults ---

collect_system_defaults() {
  local defaults=""
  local sys_dirs=(
    "$FORGE_ROOT/Modules/forge-obsidian/SYSTEM"
    "$FORGE_ROOT/Modules/forge-steering/SYSTEM"
  )

  for dir in "${sys_dirs[@]}"; do
    if [ -d "$dir" ]; then
      for f in "$dir"/*.md; do
        [ -f "$f" ] || continue
        defaults+="$(cat "$f")"$'\n\n'
      done
    fi
  done

  printf '%s' "$defaults"
}

# --- Skill discovery ---
# Outputs tab-separated lines: <relative_skill_dir>\t<skill_name>
# e.g. "./Core/skills\tInit"
#      "./Modules/forge-apple/skills\tGlance"

discover_skills() {
  local -a skill_dirs=()

  # Core skills
  [ -d "$FORGE_ROOT/Core/skills" ] && skill_dirs+=("./Core/skills")

  # Read module list (config.yaml overrides defaults.yaml)
  local -a modules=()
  local mod_src="$_DEFAULTS_FILE"
  if [ -f "$_CONFIG_FILE" ]; then
    local cfg_mods
    cfg_mods=$("$YAML" list "$_CONFIG_FILE" modules 2>/dev/null || true)
    [ -n "$cfg_mods" ] && mod_src="$_CONFIG_FILE"
  fi
  if [ -f "$mod_src" ]; then
    while IFS= read -r mod; do
      [ -n "$mod" ] && modules+=("$mod")
    done < <("$YAML" list "$mod_src" modules)
  fi

  # Resolve user root
  local user_root=""
  if [ -f "$_CONFIG_FILE" ]; then
    user_root=$("$YAML" nested "$_CONFIG_FILE" user root 2>/dev/null || true)
  fi
  if [ -z "$user_root" ] && [ -f "$_DEFAULTS_FILE" ]; then
    user_root=$("$YAML" nested "$_DEFAULTS_FILE" user root 2>/dev/null || true)
  fi
  local user_root_abs="${FORGE_USER_ROOT:-${user_root:+$FORGE_ROOT/$user_root}}"

  for mod in "${modules[@]}"; do
    local mod_dir="$FORGE_ROOT/Modules/$mod"

    # Module skills
    if [ -d "$mod_dir/skills" ] && compgen -G "$mod_dir/skills/*/SKILL.md" >/dev/null 2>&1; then
      skill_dirs+=("./Modules/$mod/skills")
    fi

    # Steering paths that contain skills
    local config="$mod_dir/config.yaml"
    [ -f "$config" ] || config="$mod_dir/defaults.yaml"
    [ -f "$config" ] || continue
    while IFS= read -r spath; do
      [ -z "$spath" ] && continue
      local abs_spath rel_spath
      if [[ "$spath" == /* ]]; then
        abs_spath="$spath"
        rel_spath="$spath"
      else
        abs_spath="${user_root_abs:-$FORGE_ROOT}/$spath"
        rel_spath="${user_root:+$user_root/}$spath"
      fi
      if [ -d "$abs_spath" ] && compgen -G "$abs_spath/*/SKILL.md" >/dev/null; then
        skill_dirs+=("./$rel_spath")
      fi
    done < <("$YAML" list "$config" steering)
  done

  # Emit skill_dir\tskill_name for each discovered skill
  for rel_dir in "${skill_dirs[@]}"; do
    local abs_dir="$FORGE_ROOT/${rel_dir#./}"
    for skill_md in "$abs_dir"/*/SKILL.md; do
      [ -f "$skill_md" ] || continue
      local skill_name
      skill_name=$(basename "$(dirname "$skill_md")")
      printf '%s\t%s\n' "$rel_dir" "$skill_name"
    done
  done
}

# --- Command discovery ---
# Outputs relative command directory paths

discover_commands() {
  local -a modules=()
  local mod_src="$_DEFAULTS_FILE"
  if [ -f "$_CONFIG_FILE" ]; then
    local cfg_mods
    cfg_mods=$("$YAML" list "$_CONFIG_FILE" modules 2>/dev/null || true)
    [ -n "$cfg_mods" ] && mod_src="$_CONFIG_FILE"
  fi
  if [ -f "$mod_src" ]; then
    while IFS= read -r mod; do
      [ -n "$mod" ] && modules+=("$mod")
    done < <("$YAML" list "$mod_src" modules)
  fi

  for mod in "${modules[@]}"; do
    local cmd_dir="$FORGE_ROOT/Modules/$mod/commands"
    [ -d "$cmd_dir" ] && echo "./Modules/$mod/commands"
  done
}

HEADER="<!-- AUTO-GENERATED by forge-update — edit source files, not this file -->"
