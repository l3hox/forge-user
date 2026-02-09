#!/usr/bin/env bash
# setup.sh — Bootstrap the Forge ecosystem.
# Run once on a fresh machine, or re-run to verify/fix dependencies.
#
# Usage:
#   ./setup.sh          # install everything
#   ./setup.sh --check  # dry-run: report missing dependencies only

set -euo pipefail

CHECK_ONLY=false
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=true

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
NC='\033[0m'

ok()   { printf "${GREEN}✓${NC} %s\n" "$1"; }
warn() { printf "${YELLOW}!${NC} %s\n" "$1"; }
fail() { printf "${RED}✗${NC} %s\n" "$1"; }

MISSING=0

# --- Helper: check if a command exists ---
need() {
  local cmd="$1" install_hint="$2" required="${3:-true}"
  if command -v "$cmd" &>/dev/null; then
    ok "$cmd ($(command -v "$cmd"))"
  elif [[ "$required" == "true" ]]; then
    fail "$cmd — MISSING (install: $install_hint)"
    MISSING=$((MISSING + 1))
  else
    warn "$cmd — not installed, optional (install: $install_hint)"
  fi
}

echo "=== Forge Ecosystem Setup ==="
echo ""

# ------------------------------------------------------------------
# 1. System prerequisites
# ------------------------------------------------------------------
echo "--- System prerequisites ---"
need "bash" "pre-installed"
need "python3" "brew install python3 OR xcode-select --install"
need "curl" "brew install curl"
need "git" "brew install git"

# ------------------------------------------------------------------
# 2. Homebrew
# ------------------------------------------------------------------
echo ""
echo "--- Package manager ---"
if command -v brew &>/dev/null; then
  ok "brew ($(brew --prefix))"
else
  fail "brew — MISSING"
  MISSING=$((MISSING + 1))
  if [[ "$CHECK_ONLY" == "false" ]]; then
    echo "Installing Homebrew..."
    /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  fi
fi

# ------------------------------------------------------------------
# 3. Rust toolchain
# ------------------------------------------------------------------
echo ""
echo "--- Rust toolchain ---"
if command -v rustc &>/dev/null; then
  ok "rustc ($(rustc --version 2>/dev/null | awk '{print $2}'))"
  ok "cargo ($(cargo --version 2>/dev/null | awk '{print $2}'))"
else
  fail "rustc/cargo — MISSING"
  MISSING=$((MISSING + 1))
  if [[ "$CHECK_ONLY" == "false" ]]; then
    echo "Installing Rust via rustup..."
    curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
    source "$HOME/.cargo/env"
  fi
fi

# ------------------------------------------------------------------
# 4. Homebrew packages
# ------------------------------------------------------------------
echo ""
echo "--- Homebrew packages ---"

BREW_PACKAGES=(
  "yt-dlp"          # YouTube metadata/subtitles
  "gh"              # GitHub CLI
)

BREW_OPTIONAL=(
  "jq"              # JSON processing (useful but not strictly required)
)

for pkg in "${BREW_PACKAGES[@]}"; do
  if command -v "$pkg" &>/dev/null; then
    ok "$pkg"
  else
    fail "$pkg — MISSING"
    MISSING=$((MISSING + 1))
    if [[ "$CHECK_ONLY" == "false" ]]; then
      echo "  Installing $pkg..."
      brew install "$pkg"
    fi
  fi
done

for pkg in "${BREW_OPTIONAL[@]}"; do
  need "$pkg" "brew install $pkg" "false"
done

# ------------------------------------------------------------------
# 5. Custom binaries
# ------------------------------------------------------------------
echo ""
echo "--- Custom binaries ---"

SCRIPT_DIR="$(builtin cd "$(dirname "$0")" && pwd)"

# ekctl — EventKit CLI (custom build, not in homebrew)
if command -v ekctl &>/dev/null; then
  ok "ekctl ($(command -v ekctl))"
else
  warn "ekctl — not installed, optional (Apple Calendar integration)"
fi

# ------------------------------------------------------------------
# 6. Rust plugins (build if needed)
# ------------------------------------------------------------------
echo ""
echo "--- Forge plugins (Rust) ---"

build_plugin() {
  local name="$1" manifest="$2" binary="$3"
  if [[ -f "$binary" ]]; then
    ok "$name (pre-built)"
  elif [[ "$CHECK_ONLY" == "false" ]] && command -v cargo &>/dev/null; then
    echo "  Building $name..."
    cargo build --release --manifest-path "$manifest" 2>/dev/null
    if [[ -f "$binary" ]]; then
      ok "$name (just built)"
    else
      fail "$name — build failed"
      MISSING=$((MISSING + 1))
    fi
  else
    fail "$name — not built (run without --check to build)"
    MISSING=$((MISSING + 1))
  fi
}

MODULES_DIR="$SCRIPT_DIR/Modules"

build_plugin "forge-tlp (safe-read, blind-metadata, tlp-guard)" \
  "$MODULES_DIR/forge-tlp/Cargo.toml" \
  "$MODULES_DIR/forge-tlp/target/release/safe-read"

build_plugin "forge-reflect (insight, reflect)" \
  "$MODULES_DIR/forge-reflect/Cargo.toml" \
  "$MODULES_DIR/forge-reflect/target/release/reflect"

build_plugin "forge-journals (build-templates)" \
  "$MODULES_DIR/forge-journals/Cargo.toml" \
  "$MODULES_DIR/forge-journals/target/release/build-templates"

# --- Run template build ---
if [[ -x "$MODULES_DIR/forge-journals/target/release/build-templates" ]]; then
  echo "  Building journal templates..."
  CLAUDE_PLUGIN_ROOT="$MODULES_DIR/forge-journals" \
  CLAUDE_PROJECT_ROOT="$SCRIPT_DIR" \
    "$MODULES_DIR/forge-journals/target/release/build-templates" \
    --safe-read "$MODULES_DIR/forge-tlp/target/release/safe-read" 2>&1 \
    | while read -r line; do echo "    $line"; done
  ok "journal templates built"
fi

# --- Plugin config consistency ---
if [[ "$CHECK_ONLY" == "true" ]]; then
  echo ""
  echo "--- Config validation ---"
  # Assert shared fields match between forge-journals and forge-reflect
  JOURNALS_SR=$(python3 -c "import json; c=json.load(open('$MODULES_DIR/forge-journals/config.json')); print(c.get('safe_read_command',''))")
  REFLECT_SR=$(python3 -c "
import yaml, sys
with open('$MODULES_DIR/forge-reflect/config.yaml') as f:
    c = yaml.safe_load(f)
print(c.get('safe_read_command',''))
" 2>/dev/null || grep '^safe_read_command:' "$MODULES_DIR/forge-reflect/config.yaml" | sed 's/^safe_read_command:[[:space:]]*//' | sed 's/^"//;s/"$//' | sed "s/^'//;s/'$//")
  if [[ "$JOURNALS_SR" == "$REFLECT_SR" ]]; then
    ok "safe_read_command consistent across modules"
  else
    warn "safe_read_command differs: forge-journals='$JOURNALS_SR' forge-reflect='$REFLECT_SR'"
  fi

  # Run tests
  echo ""
  echo "--- Module tests ---"
  if command -v cargo &>/dev/null; then
    echo "  Running forge-tlp tests..."
    cargo test --manifest-path "$MODULES_DIR/forge-tlp/Cargo.toml" --quiet 2>&1 \
      | while read -r line; do echo "    $line"; done
    echo "  Running forge-journals tests..."
    cargo test --manifest-path "$MODULES_DIR/forge-journals/Cargo.toml" --quiet 2>&1 \
      | while read -r line; do echo "    $line"; done
  else
    warn "cargo not available — skipping tests"
  fi
fi

# ------------------------------------------------------------------
# 6b. Forge shared libraries
# ------------------------------------------------------------------
echo ""
echo "--- Forge shared libraries ---"

[ -f "$SCRIPT_DIR/Core/lib/ensure-built.sh" ] && ok "forge-core (ensure-built.sh)" || { fail "forge-core missing — shared build utilities"; MISSING=$((MISSING + 1)); }
[ -f "$SCRIPT_DIR/Core/lib/strip-front.sh" ] && ok "forge-core (strip-front.sh)" || { fail "forge-core missing — strip-front shared library"; MISSING=$((MISSING + 1)); }
[ -f "$SCRIPT_DIR/Core/bin/dispatch.sh" ] && ok "forge-core (dispatch.sh)" || { fail "forge-core missing — module dispatcher"; MISSING=$((MISSING + 1)); }
[ -f "$SCRIPT_DIR/Core/bin/forge-init.sh" ] && ok "forge-core (forge-init.sh)" || { fail "forge-core missing — adapter init script"; MISSING=$((MISSING + 1)); }
[ -f "$SCRIPT_DIR/Core/bin/forge-update.sh" ] && ok "forge-core (forge-update.sh)" || { fail "forge-core missing — adapter update script"; MISSING=$((MISSING + 1)); }
for mod in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do
  mod_dir="$SCRIPT_DIR/Modules/$mod"
  if [ -f "$mod_dir/module.yaml" ]; then
    ok "$mod (module)"
  else
    fail "$mod missing — module not found at $mod_dir"; MISSING=$((MISSING + 1))
  fi
done

# ------------------------------------------------------------------
# 7. Claude Code integration
# ------------------------------------------------------------------
echo ""
echo "--- Claude Code integration ---"
PLUGIN_JSON="$SCRIPT_DIR/.claude-plugin/plugin.json"
if [[ -f "$PLUGIN_JSON" ]]; then
  name=$(python3 -c "import json; print(json.load(open('${PLUGIN_JSON}'))['name'])")
  ok "${name} plugin detected at project root"
else
  fail ".claude-plugin/plugin.json not found at project root"
  MISSING=$((MISSING + 1))
fi

# ------------------------------------------------------------------
# 8. Obsidian plugins (informational only)
# ------------------------------------------------------------------
echo ""
echo "--- Obsidian plugins (manual install) ---"
echo "  The following Obsidian community plugins are expected:"
echo "    - Actions URI (required for obsidian-uri.sh)"
echo "    - Linter (enforces frontmatter schema)"
echo "    - Folder Notes (MoC pattern)"
echo "    - Journals (daily/weekly/monthly structure)"
echo "    - Tasks (task management)"

# ------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------
echo ""
echo "================================"
if [[ "$MISSING" -eq 0 ]]; then
  printf "${GREEN}All dependencies satisfied.${NC}\n"
else
  printf "${YELLOW}%d issue(s) found.${NC}\n" "$MISSING"
  if [[ "$CHECK_ONLY" == "true" ]]; then
    echo "Run ./setup.sh (without --check) to install missing dependencies."
  fi
fi
