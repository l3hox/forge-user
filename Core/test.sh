#!/usr/bin/env bash
# Core library tests — parser.sh, load.sh, dispatch.sh
# Run: bash Core/test.sh
set -uo pipefail

CORE_DIR="$(builtin cd "$(dirname "$0")" && pwd)"
PASS=0 FAIL=0

# --- Helpers ---

_tmpdirs=()
setup() {
  _tmpdir=$(mktemp -d)
  _tmpdirs+=("$_tmpdir")
}
cleanup_all() {
  for d in "${_tmpdirs[@]}"; do
    [ -d "$d" ] && command rm -rf "$d"
  done
}
trap cleanup_all EXIT

assert_eq() {
  local label="$1" expected="$2" actual="$3"
  if [ "$expected" = "$actual" ]; then
    printf '  PASS  %s\n' "$label"
    PASS=$((PASS + 1))
  else
    printf '  FAIL  %s\n' "$label"
    printf '    expected: %s\n' "$(echo "$expected" | head -5)"
    printf '    actual:   %s\n' "$(echo "$actual" | head -5)"
    FAIL=$((FAIL + 1))
  fi
}

assert_contains() {
  local label="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then
    printf '  PASS  %s\n' "$label"
    PASS=$((PASS + 1))
  else
    printf '  FAIL  %s\n' "$label"
    printf '    expected to contain: %s\n' "$needle"
    printf '    actual: %s\n' "$(echo "$haystack" | head -5)"
    FAIL=$((FAIL + 1))
  fi
}

assert_not_contains() {
  local label="$1" needle="$2" haystack="$3"
  if echo "$haystack" | grep -qF "$needle"; then
    printf '  FAIL  %s\n' "$label"
    printf '    should not contain: %s\n' "$needle"
    FAIL=$((FAIL + 1))
  else
    printf '  PASS  %s\n' "$label"
    PASS=$((PASS + 1))
  fi
}

assert_empty() {
  local label="$1" actual="$2"
  if [ -z "$actual" ]; then
    printf '  PASS  %s\n' "$label"
    PASS=$((PASS + 1))
  else
    printf '  FAIL  %s\n' "$label"
    printf '    expected empty, got: %s\n' "$(echo "$actual" | head -3)"
    FAIL=$((FAIL + 1))
  fi
}

# Source libraries once (main shell — counters propagate)
source "$CORE_DIR/lib/parser.sh"
source "$CORE_DIR/../Modules/forge-load/src/load.sh"

# ============================================================
# parser.sh
# ============================================================
printf '\n=== parser.sh ===\n'

setup

printf '%s\n' \
  'system:' \
  '  - src/SYSTEM.md' \
  '  - src/EXTRA.md' \
  'user: []' > "$_tmpdir/list-block.yaml"

result=$(parse_yaml_list "$_tmpdir/list-block.yaml" "system")
assert_eq "parse_yaml_list: block style" "src/SYSTEM.md
src/EXTRA.md" "$result"

result=$(parse_yaml_list "$_tmpdir/list-block.yaml" "user")
assert_empty "parse_yaml_list: empty inline []" "$result"

printf '%s\n' 'items: [a, b, c]' > "$_tmpdir/list-inline.yaml"
result=$(parse_yaml_list "$_tmpdir/list-inline.yaml" "items")
assert_eq "parse_yaml_list: inline [a, b, c]" "a
b
c" "$result"

result=$(parse_yaml_list "$_tmpdir/list-block.yaml" "nonexistent")
assert_empty "parse_yaml_list: missing key" "$result"

result=$(parse_yaml_list "$_tmpdir/no-such-file.yaml" "system")
assert_empty "parse_yaml_list: missing file" "$result"

# --- parse_yaml_map ---

printf '%s\n' \
  'metadata:' \
  '  name: title' \
  '  description: description' \
  'other: value' > "$_tmpdir/map.yaml"

result=$(parse_yaml_map "$_tmpdir/map.yaml" "metadata")
assert_eq "parse_yaml_map: two entries" "name	title
description	description" "$result"

result=$(parse_yaml_map "$_tmpdir/map.yaml" "nonexistent")
assert_empty "parse_yaml_map: missing key" "$result"

# List values: key: [a, b] emits one row per item
printf '%s\n' \
  'metadata:' \
  '  name: [name, title]' \
  '  description: description' > "$_tmpdir/map-list.yaml"

result=$(parse_yaml_map "$_tmpdir/map-list.yaml" "metadata")
assert_eq "parse_yaml_map: list value expands" "name	name
name	title
description	description" "$result"

# --- parse_yaml_value ---

printf '%s\n' \
  'name: forge-obsidian' \
  'version: 0.2.0' \
  'description: Obsidian conventions' > "$_tmpdir/scalar.yaml"

result=$(parse_yaml_value "$_tmpdir/scalar.yaml" "name")
assert_eq "parse_yaml_value: string" "forge-obsidian" "$result"

result=$(parse_yaml_value "$_tmpdir/scalar.yaml" "version")
assert_eq "parse_yaml_value: version" "0.2.0" "$result"

result=$(parse_yaml_value "$_tmpdir/scalar.yaml" "missing" "default_val")
assert_eq "parse_yaml_value: default" "default_val" "$result"

# --- resolve_path ---

mkdir -p "$_tmpdir/module/src" "$_tmpdir/project/shared"
touch "$_tmpdir/module/src/SYSTEM.md" "$_tmpdir/project/shared/extra.md"

result=$(resolve_path "src/SYSTEM.md" "$_tmpdir/module" "$_tmpdir/project")
assert_eq "resolve_path: module-local" "$_tmpdir/module/src/SYSTEM.md" "$result"

result=$(resolve_path "shared/extra.md" "$_tmpdir/module" "$_tmpdir/project")
assert_eq "resolve_path: project fallback" "$_tmpdir/project/shared/extra.md" "$result"

result=$(resolve_path "nonexistent.md" "$_tmpdir/module" "$_tmpdir/project")
assert_empty "resolve_path: not found" "$result"

result=$(resolve_path "$_tmpdir/module/src/SYSTEM.md" "$_tmpdir/module" "$_tmpdir/project")
assert_eq "resolve_path: absolute path" "$_tmpdir/module/src/SYSTEM.md" "$result"

# ============================================================
# load.sh — strip_front
# ============================================================
printf '\n=== load.sh: strip_front ===\n'

setup

printf -- '---\ntitle: Test\ntags:\n  - foo\n---\n# Heading\nBody line 1\nBody line 2\n' > "$_tmpdir/with-fm.md"
result=$(strip_front "$_tmpdir/with-fm.md")
assert_eq "strip_front: strips frontmatter + H1" "Body line 1
Body line 2" "$result"

printf 'No frontmatter\nJust body\n' > "$_tmpdir/no-fm.md"
result=$(strip_front "$_tmpdir/no-fm.md")
assert_eq "strip_front: no frontmatter passthrough" "No frontmatter
Just body" "$result"

printf -- '---\ntitle: Empty body\n---\n# Only heading\n' > "$_tmpdir/empty-body.md"
result=$(strip_front "$_tmpdir/empty-body.md")
assert_empty "strip_front: heading-only file" "$result"

# ============================================================
# load.sh — transform_front
# ============================================================
printf '\n=== load.sh: transform_front ===\n'

setup

printf -- '---\ntitle: My Skill\ndescription: USE WHEN testing\nkeywords:\n  - foo\ntags:\n  - bar\n---\n# My Skill\nBody content\n' > "$_tmpdir/mapped.md"

field_map=$(printf 'name\ttitle\ndescription\tdescription')
result=$(transform_front "$_tmpdir/mapped.md" "$field_map")
assert_contains "transform_front: emits name" "name: My Skill" "$result"
assert_contains "transform_front: emits description" "description: USE WHEN testing" "$result"
assert_contains "transform_front: emits body" "Body content" "$result"
assert_not_contains "transform_front: keywords stripped" "keywords" "$result"

result=$(transform_front "$_tmpdir/mapped.md" "")
assert_eq "transform_front: no map strips all" "Body content" "$result"

result=$(transform_front "$_tmpdir/mapped.md" "$field_map")
first_line=$(echo "$result" | head -1)
assert_eq "transform_front: starts with ---" "---" "$first_line"

# Multi-value fallback: name: [name, title] — first match wins
printf -- '---\ntitle: Fallback Title\ndescription: Some desc\n---\n# Test\nFallback body\n' > "$_tmpdir/fallback.md"
field_map_multi=$(printf 'name\tname\nname\ttitle\ndescription\tdescription')
result=$(transform_front "$_tmpdir/fallback.md" "$field_map_multi")
assert_contains "transform_front: fallback to title" "name: Fallback Title" "$result"

# When primary source exists, use it instead of fallback
printf -- '---\nname: Primary Name\ntitle: Fallback Title\ndescription: Some desc\n---\n# Test\nPrimary body\n' > "$_tmpdir/primary.md"
result=$(transform_front "$_tmpdir/primary.md" "$field_map_multi")
assert_contains "transform_front: primary wins over fallback" "name: Primary Name" "$result"
# Should NOT also emit title as name
name_count=$(echo "$result" | grep -c "^name:" || true)
assert_eq "transform_front: no duplicate output fields" "1" "$name_count"

# ============================================================
# load.sh — load_context
# ============================================================
printf '\n=== load.sh: load_context ===\n'

setup

# --- Empty config ---
printf 'system: []\nuser: []\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp")
assert_empty "load_context: empty config" "$result"

# --- Single system file ---
mkdir -p "$_tmpdir/src"
printf -- '---\ntitle: Test\n---\n# Test\nSystem content\n' > "$_tmpdir/src/SYSTEM.md"
printf 'system:\n  - src/SYSTEM.md\nuser: []\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp")
assert_contains "load_context: loads system file" "System content" "$result"

# --- Directory entry loads all .md ---
mkdir -p "$_tmpdir/docs"
printf -- '---\ntitle: A\n---\n# A\nDoc A\n' > "$_tmpdir/docs/a.md"
printf -- '---\ntitle: B\n---\n# B\nDoc B\n' > "$_tmpdir/docs/b.md"
printf 'system:\n  - docs\nuser: []\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp")
assert_contains "load_context: dir entry loads a.md" "Doc A" "$result"
assert_contains "load_context: dir entry loads b.md" "Doc B" "$result"

# --- Section header ---
printf 'system:\n  - src/SYSTEM.md\nuser: []\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp" "My Section")
assert_contains "load_context: section header" "## My Section" "$result"

# --- Metadata mapping from config ---
printf -- '---\ntitle: Mapped\ndescription: USE WHEN mapped\nkeywords:\n  - noise\n---\n# Mapped\nMapped body\n' > "$_tmpdir/src/SYSTEM.md"
printf 'system:\n  - src/SYSTEM.md\nuser: []\nmetadata:\n  name: title\n  description: description\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp")
assert_contains "load_context: metadata name renamed" "name: Mapped" "$result"
assert_contains "load_context: metadata description kept" "description: USE WHEN mapped" "$result"
assert_not_contains "load_context: keywords stripped" "keywords" "$result"

# --- Multi-value metadata mapping from config ---
printf -- '---\ntitle: Fallback Name\ndescription: USE WHEN fallback\n---\n# Fallback\nMulti body\n' > "$_tmpdir/src/SYSTEM.md"
printf 'system:\n  - src/SYSTEM.md\nuser: []\nmetadata:\n  name: [name, title]\n  description: description\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp")
assert_contains "load_context: multi-value fallback" "name: Fallback Name" "$result"

# --- User content loaded after system ---
mkdir -p "$_tmpdir/user"
printf -- '---\ntitle: User Note\n---\n# User\nUser content\n' > "$_tmpdir/user/custom.md"
printf 'system:\n  - src/SYSTEM.md\nuser:\n  - user/custom.md\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp")
assert_contains "load_context: user content loaded" "User content" "$result"

# --- --index-only: metadata without body ---
printf -- '---\ntitle: Index Test\ndescription: USE WHEN indexing\nkeywords:\n  - noise\n---\n# Index\nFull body here\n' > "$_tmpdir/src/SYSTEM.md"
printf 'system:\n  - src/SYSTEM.md\nuser: []\nmetadata:\n  name: title\n  description: description\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp" --index-only)
assert_contains "load_context --index-only: has metadata" "name: Index Test" "$result"
assert_contains "load_context --index-only: has description" "description: USE WHEN indexing" "$result"
assert_not_contains "load_context --index-only: no body" "Full body here" "$result"
# --- delimiter check uses assert_eq on first line (grep chokes on ---)
first_line=$(echo "$result" | head -1)
assert_eq "load_context --index-only: starts with ---" "---" "$first_line"

# --- --index-only with section header ---
result=$(load_context "$_tmpdir" "/tmp" "My Section" --index-only)
assert_contains "load_context --index-only + header: has header" "## My Section" "$result"
assert_not_contains "load_context --index-only + header: no body" "Full body here" "$result"

# --- --index-only without metadata config strips to nothing ---
printf 'system:\n  - src/SYSTEM.md\nuser: []\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "/tmp" --index-only)
assert_empty "load_context --index-only no mapping: empty" "$result"

# --- Project-root fallback ---
projdir=$(mktemp -d)
_tmpdirs+=("$projdir")
mkdir -p "$projdir/shared"
printf -- '---\ntitle: Shared\n---\n# Shared\nProject content\n' > "$projdir/shared/note.md"
printf 'system:\n  - shared/note.md\nuser: []\n' > "$_tmpdir/config.yaml"
result=$(load_context "$_tmpdir" "$projdir")
assert_contains "load_context: project-root fallback" "Project content" "$result"

# ============================================================
# load.sh — convention mode (no config file)
# ============================================================
printf '\n=== load.sh: convention mode ===\n'

setup

# Convention mode with module.yaml metadata
mkdir -p "$_tmpdir/conv-mod/skills/TestSkill"
printf -- '---\nname: TestSkill\ndescription: USE WHEN testing\nkeywords:\n  - noise\n---\n# TestSkill\nConvention body\n' > "$_tmpdir/conv-mod/skills/TestSkill/SKILL.md"
printf 'name: conv-mod\nversion: 0.1.0\nmetadata:\n  name: [name, title]\n  description: description\n' > "$_tmpdir/conv-mod/module.yaml"

result=$(load_context "$_tmpdir/conv-mod" "/tmp")
assert_contains "convention: loads SKILL.md body" "Convention body" "$result"
assert_contains "convention: has name" "name: TestSkill" "$result"

# Convention mode --index-only
result=$(load_context "$_tmpdir/conv-mod" "/tmp" --index-only)
assert_contains "convention --index-only: has metadata" "name: TestSkill" "$result"
assert_not_contains "convention --index-only: no body" "Convention body" "$result"

# Convention mode without module.yaml (raw frontmatter)
setup
mkdir -p "$_tmpdir/raw-mod/skills/RawSkill"
printf -- '---\ntitle: RawSkill\nkeywords:\n  - noise\n---\n# RawSkill\nRaw body\n' > "$_tmpdir/raw-mod/skills/RawSkill/SKILL.md"

result=$(load_context "$_tmpdir/raw-mod" "/tmp")
assert_contains "convention no module.yaml: loads body" "Raw body" "$result"

# Convention mode --index-only without metadata → empty
result=$(load_context "$_tmpdir/raw-mod" "/tmp" --index-only)
assert_empty "convention --index-only no metadata: empty" "$result"

# Convention mode with User.md
setup
mkdir -p "$_tmpdir/user-mod/skills/UserSkill"
printf -- '---\nname: UserSkill\n---\n# UserSkill\nSkill body\n' > "$_tmpdir/user-mod/skills/UserSkill/SKILL.md"
printf '## User Rules\n\n- Custom rule\n' > "$_tmpdir/user-mod/skills/UserSkill/User.md"

result=$(load_context "$_tmpdir/user-mod" "/tmp")
assert_contains "convention: loads User.md" "Custom rule" "$result"

# Convention mode --index-only skips User.md
result=$(load_context "$_tmpdir/user-mod" "/tmp" --index-only)
assert_not_contains "convention --index-only: no User.md" "Custom rule" "$result"

# ============================================================
# dispatch.sh — module_handles_event
# ============================================================
printf '\n=== dispatch.sh: module_handles_event ===\n'

setup

MODULE_BASE="$_tmpdir"
module_handles_event() {
  local mod="$1" event="$2"
  local module_yaml="$MODULE_BASE/$mod/module.yaml"
  if [ -f "$module_yaml" ]; then
    local events
    events=$(parse_yaml_list "$module_yaml" "events")
    if [ -n "$events" ]; then
      echo "$events" | grep -qx "$event" && return 0
      return 1
    fi
  fi
  [ -f "$MODULE_BASE/$mod/hooks/${event,,}.sh" ] && return 0
  return 1
}

# Module with events field
mkdir -p "$_tmpdir/mod-a"
printf 'name: mod-a\nevents:\n  - SessionStart\n  - Stop\n' > "$_tmpdir/mod-a/module.yaml"

module_handles_event "mod-a" "SessionStart" && rc=0 || rc=$?
assert_eq "module_handles_event: listed event" "0" "$rc"

module_handles_event "mod-a" "PreToolUse" && rc=0 || rc=$?
assert_eq "module_handles_event: unlisted event" "1" "$rc"

# Module without events (fallback to file check)
mkdir -p "$_tmpdir/mod-b/hooks"
printf 'name: mod-b\n' > "$_tmpdir/mod-b/module.yaml"
touch "$_tmpdir/mod-b/hooks/sessionstart.sh"

module_handles_event "mod-b" "sessionstart" && rc=0 || rc=$?
assert_eq "module_handles_event: fallback file exists" "0" "$rc"

module_handles_event "mod-b" "stop" && rc=0 || rc=$?
assert_eq "module_handles_event: fallback file missing" "1" "$rc"

# ============================================================
# Integration: forge-obsidian dispatch + standalone
# ============================================================
printf '\n=== integration: forge-obsidian ===\n'

OBSIDIAN_MOD="$CORE_DIR/../Modules/forge-obsidian"
if [ -d "$OBSIDIAN_MOD" ]; then
  # Dispatch mode — module.yaml has events: [SessionStart], convention mode emits metadata
  result=$(bash "$CORE_DIR/bin/dispatch.sh" SessionStart < /dev/null 2>/dev/null) || true
  assert_contains "dispatch: obsidian metadata emitted" "name: ObsidianConventions" "$result"

  # Dispatch mode — config.yaml override with events: [] disables SessionStart
  printf 'events: []\n' > "$OBSIDIAN_MOD/config.yaml"
  result=$(bash "$CORE_DIR/bin/dispatch.sh" SessionStart < /dev/null 2>/dev/null) || true
  assert_not_contains "dispatch: config override disables obsidian" "ObsidianConventions" "$result"
  command rm -f "$OBSIDIAN_MOD/config.yaml"

  # Standalone mode with forge-load — emits --index-only metadata (no body)
  result=$(FORGE_MODULE_ROOT="$OBSIDIAN_MOD" CLAUDE_PROJECT_ROOT="$CORE_DIR/.." bash "$OBSIDIAN_MOD/hooks/session-start.sh" < /dev/null 2>/dev/null) || true
  assert_contains "standalone: obsidian metadata emitted" "name: ObsidianConventions" "$result"
  assert_not_contains "standalone: --index-only has no body" "## Obsidian Conventions" "$result"
else
  printf '  SKIP  forge-obsidian not found\n'
fi

# ============================================================
# _resolve_config
# ============================================================
printf '\n=== _resolve_config ===\n'

setup
source "$CORE_DIR/../Modules/forge-load/src/load.sh"

# config.yaml takes precedence
mkdir -p "$_tmpdir/mod-cfg"
printf 'user: []\n' > "$_tmpdir/mod-cfg/defaults.yaml"
printf 'user:\n  - custom.md\n' > "$_tmpdir/mod-cfg/config.yaml"
result=$(_resolve_config "$_tmpdir/mod-cfg")
assert_eq "_resolve_config: config.yaml wins" "$_tmpdir/mod-cfg/config.yaml" "$result"

# Falls back to defaults.yaml
mkdir -p "$_tmpdir/mod-def"
printf 'user: []\n' > "$_tmpdir/mod-def/defaults.yaml"
result=$(_resolve_config "$_tmpdir/mod-def")
assert_eq "_resolve_config: defaults.yaml fallback" "$_tmpdir/mod-def/defaults.yaml" "$result"

# Neither file → empty
mkdir -p "$_tmpdir/mod-none"
result=$(_resolve_config "$_tmpdir/mod-none")
assert_eq "_resolve_config: no config → empty" "" "$result"

# ============================================================
# load_user_content
# ============================================================
printf '\n=== load_user_content ===\n'

setup
source "$CORE_DIR/../Modules/forge-load/src/load.sh"

# With user content
mkdir -p "$_tmpdir/uc-mod"
printf -- '---\ntitle: Extra\n---\n\n## Extra Rules\n\n- Custom rule\n' > "$_tmpdir/uc-mod/extra.md"
cat > "$_tmpdir/uc-mod/defaults.yaml" <<'YAML'
system: []
user:
  - extra.md
metadata: {}
YAML
result=$(load_user_content "$_tmpdir/uc-mod" "$_tmpdir")
assert_contains "load_user_content: has body" "Custom rule" "$result"
# Frontmatter should be stripped
[[ "$result" != *"title: Extra"* ]] && {
  printf '  PASS  load_user_content: frontmatter stripped\n'
  PASS=$((PASS + 1))
} || {
  printf '  FAIL  load_user_content: frontmatter stripped\n'
  FAIL=$((FAIL + 1))
}

# Empty user list
setup
mkdir -p "$_tmpdir/uc-empty"
cat > "$_tmpdir/uc-empty/defaults.yaml" <<'YAML'
system: []
user: []
YAML
result=$(load_user_content "$_tmpdir/uc-empty" "$_tmpdir")
assert_eq "load_user_content: empty user → no output" "" "$result"

# ============================================================
# !`command` processing
# ============================================================
printf '\n=== !command processing ===\n'

setup
source "$CORE_DIR/../Modules/forge-load/src/load.sh"

# SKILL.md with inline content + !`command`
mkdir -p "$_tmpdir/cmd-mod"
cat > "$_tmpdir/cmd-mod/skill.md" <<'MD'
---
name: TestSkill
description: Test skill
---

## Test Content

- Inline rule

!`echo "dynamic content injected"`
MD
cat > "$_tmpdir/cmd-mod/defaults.yaml" <<'YAML'
system:
  - skill.md
user: []
metadata:
  name: name
  description: description
YAML
result=$(load_context "$_tmpdir/cmd-mod" "$_tmpdir")
assert_contains "!command: inline content present" "Inline rule" "$result"
assert_contains "!command: dynamic content injected" "dynamic content injected" "$result"
# The !` line itself should not appear
[[ "$result" != *'!`'* ]] && {
  printf '  PASS  !command: backtick line removed\n'
  PASS=$((PASS + 1))
} || {
  printf '  FAIL  !command: backtick line removed\n'
  FAIL=$((FAIL + 1))
}

# --index-only should NOT execute commands
result=$(load_context "$_tmpdir/cmd-mod" "$_tmpdir" --index-only)
[[ "$result" != *"dynamic content"* ]] && {
  printf '  PASS  !command: --index-only skips execution\n'
  PASS=$((PASS + 1))
} || {
  printf '  FAIL  !command: --index-only skips execution\n'
  FAIL=$((FAIL + 1))
}

# ============================================================
# Summary
# ============================================================
printf '\n=== Results ===\n'
printf '  %d passed, %d failed\n\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] && exit 0 || exit 1
