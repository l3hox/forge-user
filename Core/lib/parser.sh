#!/usr/bin/env bash
# Forge Core — standardized YAML config parser.
# Source this file to get parse_yaml_value, parse_yaml_list, and resolve_path.
#
# Pure bash + awk — no yq dependency.
# Handles simple YAML: scalar values and flat lists. Not a full YAML parser.

# parse_yaml_value FILE KEY [DEFAULT]
# Extract a single scalar value for a top-level key.
# Returns default (or empty) if key not found.
parse_yaml_value() {
  local file="$1" key="$2" default="${3:-}"
  [ -f "$file" ] || { echo "$default"; return; }

  local value
  value=$(awk -v key="$key" '
    $0 ~ "^" key ":" {
      sub("^" key ":[[:space:]]*", "")
      # Strip quotes
      gsub(/^["'"'"']|["'"'"']$/, "")
      print
      exit
    }
  ' "$file")

  echo "${value:-$default}"
}

# parse_yaml_list FILE KEY
# Extract items from a YAML list under a top-level key.
# Outputs one item per line. Returns nothing if key not found or list is empty.
parse_yaml_list() {
  local file="$1" key="$2"
  [ -f "$file" ] || return 0

  awk -v key="$key" '
    # Match the key line
    $0 ~ "^" key ":" {
      # Check for flow syntax on same line: key: [a, b, c]
      if (match($0, /\[.*\]/)) {
        content = substr($0, RSTART + 1, RLENGTH - 2)
        n = split(content, items, ",")
        for (i = 1; i <= n; i++) {
          val = items[i]
          gsub(/^[[:space:]]*["'"'"']?|["'"'"']?[[:space:]]*$/, "", val)
          if (val != "") print val
        }
        exit
      }
      # Block list follows on subsequent lines
      in_list = 1
      next
    }
    in_list {
      # Stop at next top-level key or end of file
      if (/^[a-zA-Z_]/ || /^---/) exit
      # Match list items: "  - value"
      if (/^[[:space:]]*-/) {
        val = $0
        sub(/^[[:space:]]*-[[:space:]]*/, "", val)
        sub(/[[:space:]]+#.*$/, "", val)
        gsub(/^["'"'"']|["'"'"']$/, "", val)
        if (val != "") print val
      }
    }
  ' "$file"
}

# parse_yaml_map FILE KEY
# Extract key: value pairs from a YAML mapping under a top-level key.
# Outputs one "key\tvalue" pair per line (tab-separated).
# Scalar values emit one row. List values (key: [a, b]) emit one row per item,
# all with the same key — enables "first match wins" fallback chains.
parse_yaml_map() {
  local file="$1" key="$2"
  [ -f "$file" ] || return 0

  awk -v key="$key" '
    $0 ~ "^" key ":" {
      val = $0
      sub("^" key ":[[:space:]]*", "", val)
      if (val == "" || val ~ /^#/) {
        in_map = 1
        next
      }
    }
    in_map {
      if (/^[a-zA-Z_]/ || /^---/ || /^$/) exit
      if (/^[[:space:]]+[a-zA-Z_-]+:/) {
        src = $0
        sub(/^[[:space:]]+/, "", src)
        idx = index(src, ":")
        k = substr(src, 1, idx - 1)
        v = substr(src, idx + 1)
        gsub(/^[[:space:]]*/, "", v)
        # List value: key: [a, b, c] — emit one row per item
        if (match(v, /^\[.*\]/)) {
          content = substr(v, RSTART + 1, RLENGTH - 2)
          n = split(content, items, ",")
          for (i = 1; i <= n; i++) {
            item = items[i]
            gsub(/^[[:space:]]*["'"'"']?|["'"'"']?[[:space:]]*$/, "", item)
            if (item != "") print k "\t" item
          }
        } else {
          # Scalar value
          gsub(/["'"'"']?[[:space:]]*$/, "", v)
          gsub(/^["'"'"']/, "", v)
          if (k != "" && v != "") print k "\t" v
        }
      }
    }
  ' "$file"
}

# resolve_path PATH MODULE_ROOT PROJECT_ROOT
# Resolve a config path to an absolute path.
# Strategy: try module-local first, fall back to project root.
resolve_path() {
  local path="$1" module_root="$2" project_root="$3"

  # Absolute paths: check directly
  if [[ "$path" == /* ]] && [ -e "$path" ]; then
    echo "$path"
  elif [ -e "$module_root/$path" ]; then
    echo "$module_root/$path"
  elif [ -e "$project_root/$path" ]; then
    echo "$project_root/$path"
  fi
  # Returns empty if not found at any location
}
