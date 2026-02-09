#!/usr/bin/env bash
# verify.sh — Forge deployment smoke tests.
# Run after setup.sh to confirm everything works.
#
# Usage: bash verify.sh
set -uo pipefail

FORGE_ROOT="$(builtin cd "$(dirname "$0")" && pwd)"
PASS=0 FAIL=0 WARN=0

ok()   { printf '  PASS  %s\n' "$1"; PASS=$((PASS + 1)); }
warn() { printf '  WARN  %s\n' "$1"; WARN=$((WARN + 1)); }
fail() { printf '  FAIL  %s\n' "$1"; FAIL=$((FAIL + 1)); }

echo "=== Forge Verification ==="
echo ""

# ------------------------------------------------------------------
# 1. Core framework files
# ------------------------------------------------------------------
echo "--- Core framework ---"
[ -f "$FORGE_ROOT/Core/bin/dispatch.sh" ]       && ok "dispatch.sh"    || fail "dispatch.sh missing"
[ -f "$FORGE_ROOT/Core/hooks/hooks.json" ]      && ok "hooks.json"     || fail "hooks.json missing"
[ -f "$FORGE_ROOT/forge.yaml" ]                 && ok "forge.yaml"     || fail "forge.yaml missing"
[ -f "$FORGE_ROOT/.claude-plugin/plugin.json" ] && ok "plugin.json"    || fail "plugin.json missing"

# ------------------------------------------------------------------
# 2. Shared libraries
# ------------------------------------------------------------------
echo ""
echo "--- Shared libraries ---"
for lib in parser.sh strip-front.sh ensure-built.sh; do
  [ -f "$FORGE_ROOT/Core/lib/$lib" ] && ok "Core/lib/$lib" || fail "Core/lib/$lib missing"
done
[ -f "$FORGE_ROOT/Modules/forge-load/src/load.sh" ] \
  && ok "forge-load/src/load.sh" \
  || fail "forge-load/src/load.sh missing"

# ------------------------------------------------------------------
# 3. Module presence
# ------------------------------------------------------------------
echo ""
echo "--- Modules ---"
for mod in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect forge-load; do
  [ -f "$FORGE_ROOT/Modules/$mod/module.yaml" ] \
    && ok "$mod" \
    || fail "$mod — module.yaml missing"
done

# ------------------------------------------------------------------
# 4. Module config resolution
# ------------------------------------------------------------------
echo ""
echo "--- Module configs ---"
for mod in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do
  dir="$FORGE_ROOT/Modules/$mod"
  if [ -f "$dir/config.yaml" ]; then
    ok "$mod — config.yaml (user override)"
  elif [ -f "$dir/defaults.yaml" ]; then
    ok "$mod — defaults.yaml"
  elif [ -f "$dir/config.json" ]; then
    ok "$mod — config.json"
  else
    warn "$mod — no config found"
  fi
done

# ------------------------------------------------------------------
# 5. forge-load module
# ------------------------------------------------------------------
echo ""
echo "--- forge-load ---"
[ -f "$FORGE_ROOT/Modules/forge-load/module.yaml" ] \
  && ok "forge-load/module.yaml" \
  || fail "forge-load/module.yaml missing"
[ -f "$FORGE_ROOT/Modules/forge-load/src/load.sh" ] \
  && ok "forge-load/src/load.sh" \
  || fail "forge-load/src/load.sh missing"
# Verify load.sh sources cleanly
if bash -c "source '$FORGE_ROOT/Modules/forge-load/src/load.sh' && type load_context &>/dev/null" 2>/dev/null; then
  ok "forge-load — load_context available"
else
  fail "forge-load — load_context not available after sourcing"
fi

# ------------------------------------------------------------------
# 6. Rust binaries
# ------------------------------------------------------------------
echo ""
echo "--- Rust binaries ---"
for bin in safe-read blind-metadata tlp-guard; do
  [ -f "$FORGE_ROOT/Modules/forge-tlp/target/release/$bin" ] \
    && ok "forge-tlp/$bin" \
    || fail "forge-tlp/$bin not built"
done
for bin in reflect insight; do
  [ -f "$FORGE_ROOT/Modules/forge-reflect/target/release/$bin" ] \
    && ok "forge-reflect/$bin" \
    || fail "forge-reflect/$bin not built"
done
[ -f "$FORGE_ROOT/Modules/forge-journals/target/release/build-templates" ] \
  && ok "forge-journals/build-templates" \
  || fail "forge-journals/build-templates not built"

# ------------------------------------------------------------------
# 7. Skill discovery
# ------------------------------------------------------------------
echo ""
echo "--- Skill registration ---"
if command -v python3 &>/dev/null && [ -f "$FORGE_ROOT/.claude-plugin/plugin.json" ]; then
  while IFS= read -r skill_dir; do
    found=$(find "$FORGE_ROOT/$skill_dir" -name "SKILL.md" 2>/dev/null | head -1)
    if [ -n "$found" ]; then
      skill_name=$(basename "$(dirname "$found")")
      ok "$skill_dir — $skill_name/SKILL.md"
    else
      fail "$skill_dir — no SKILL.md found"
    fi
  done < <(python3 -c "
import json, sys
with open('$FORGE_ROOT/.claude-plugin/plugin.json') as f:
    p = json.load(f)
for s in p.get('skills', []):
    print(s)
")
else
  warn "Skipped — python3 or plugin.json not available"
fi

# ------------------------------------------------------------------
# 8. Hook dispatch (functional)
# ------------------------------------------------------------------
echo ""
echo "--- Hook dispatch ---"

# SessionStart should produce output (context injection)
ss_output=$(CLAUDE_PLUGIN_ROOT="$FORGE_ROOT" bash "$FORGE_ROOT/Core/bin/dispatch.sh" SessionStart < /dev/null 2>/dev/null)
ss_exit=$?
if [ "$ss_exit" -eq 0 ] && [ -n "$ss_output" ]; then
  ok "SessionStart — exit $ss_exit, output present"
elif [ "$ss_exit" -eq 0 ]; then
  warn "SessionStart — exit 0 but no output (modules may need config)"
else
  fail "SessionStart — exit $ss_exit"
fi

# PreToolUse with a non-governed file should exit 0
ptu_exit=0
echo '{"tool_name":"Read","tool_input":{"file_path":"/tmp/forge-verify-test.txt"}}' | \
  CLAUDE_PLUGIN_ROOT="$FORGE_ROOT" bash "$FORGE_ROOT/Core/bin/dispatch.sh" PreToolUse >/dev/null 2>&1 || ptu_exit=$?
if [ "$ptu_exit" -eq 0 ]; then
  ok "PreToolUse (non-governed) — exit 0"
else
  fail "PreToolUse (non-governed) — exit $ptu_exit (expected 0)"
fi

# ------------------------------------------------------------------
# 9. Core library tests
# ------------------------------------------------------------------
echo ""
echo "--- Core tests ---"
if [ -f "$FORGE_ROOT/Core/test.sh" ]; then
  test_output=$(bash "$FORGE_ROOT/Core/test.sh" 2>&1)
  test_exit=$?
  if echo "$test_output" | grep -q "0 failed"; then
    pass_count=$(echo "$test_output" | grep -oE '[0-9]+ passed' | grep -oE '[0-9]+')
    ok "Core tests — $pass_count passed"
  else
    fail_count=$(echo "$test_output" | grep -oE '[0-9]+ failed' | grep -oE '[0-9]+')
    fail "Core tests — $fail_count failed"
  fi
else
  warn "Core/test.sh not found"
fi

# ------------------------------------------------------------------
# Summary
# ------------------------------------------------------------------
echo ""
echo "================================"
TOTAL=$((PASS + FAIL + WARN))
printf '%d passed, %d failed, %d warnings (%d total)\n' "$PASS" "$FAIL" "$WARN" "$TOTAL"
if [ "$FAIL" -eq 0 ]; then
  printf 'Status: ALL CHECKS PASSED\n'
  exit 0
else
  printf 'Status: %d FAILURE(S) — see VERIFY.md for diagnostic guidance\n' "$FAIL"
  exit 1
fi
