# Forge Verification Guide

This document teaches you how to diagnose Forge issues. Use it when something isn't working, or after installation to confirm everything is healthy.

For automated smoke tests, run `bash verify.sh`.

---

## Quick Health Check

```bash
bash verify.sh
```

If all checks pass, the system is healthy. If not, use the diagnostic sections below to investigate.

---

## Diagnostic Sections

### 1. Core Framework Files

These files must exist for the dispatcher to work.

```bash
FORGE_ROOT="$(pwd)"  # or wherever forge is installed

# Core dispatcher and hooks
test -f "$FORGE_ROOT/Core/bin/dispatch.sh"    && echo "PASS dispatch.sh"    || echo "FAIL dispatch.sh"
test -f "$FORGE_ROOT/Core/hooks/hooks.json"   && echo "PASS hooks.json"    || echo "FAIL hooks.json"
test -f "$FORGE_ROOT/forge.yaml"              && echo "PASS forge.yaml"    || echo "FAIL forge.yaml"
test -f "$FORGE_ROOT/.claude-plugin/plugin.json" && echo "PASS plugin.json" || echo "FAIL plugin.json"
```

**If dispatch.sh is missing:** Core directory may not have been cloned. Check `ls Core/bin/`.
**If hooks.json is missing:** Claude Code won't register any events. Check `ls Core/hooks/`.
**If forge.yaml is missing:** No modules will execute. The dispatcher reads this for execution order.
**If plugin.json is missing:** Claude Code won't discover the plugin. Check `.claude-plugin/` directory.

### 2. Shared Libraries

The dispatcher and modules depend on these shared libraries.

```bash
test -f "$FORGE_ROOT/Core/lib/parser.sh"      && echo "PASS parser.sh"      || echo "FAIL parser.sh"
test -f "$FORGE_ROOT/Core/lib/strip-front.sh"  && echo "PASS strip-front.sh" || echo "FAIL strip-front.sh"
test -f "$FORGE_ROOT/Core/lib/load.sh"         && echo "PASS load.sh"        || echo "FAIL load.sh"
test -f "$FORGE_ROOT/Core/lib/ensure-built.sh" && echo "PASS ensure-built.sh"|| echo "FAIL ensure-built.sh"
```

**If parser.sh is missing:** `parse_yaml_list` and `parse_yaml_map` won't be available. Module metadata parsing fails.
**If load.sh is missing:** Content loading for skills and SessionStart hooks breaks.

### 3. Module Presence

All 6 modules should exist with a `module.yaml`.

```bash
for mod in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do
  test -f "$FORGE_ROOT/Modules/$mod/module.yaml" \
    && echo "PASS $mod" \
    || echo "FAIL $mod — module.yaml missing"
done
```

**If a module is missing:** Likely a submodule init issue. Run `git submodule update --init --recursive`.
**If module.yaml is missing but directory exists:** The submodule checked out but may be on the wrong branch.

### 4. Module Config Resolution

Each module should have `defaults.yaml` (shipped) and optionally `config.yaml` (user override).

```bash
for mod in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do
  dir="$FORGE_ROOT/Modules/$mod"
  if [ -f "$dir/config.yaml" ]; then
    echo "PASS $mod — config.yaml (user override)"
  elif [ -f "$dir/defaults.yaml" ]; then
    echo "PASS $mod — defaults.yaml (shipped default)"
  else
    echo "WARN $mod — no config found (module may not need one)"
  fi
done
```

**Config resolution order:** `config.yaml` > `defaults.yaml`. The `_resolve_config()` function in `load.sh` handles this.

### 5. Standalone Loader Copies

Each module ships `lib/load.sh` for standalone operation. These should be identical to `Core/lib/load.sh`.

```bash
for mod in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do
  mod_loader="$FORGE_ROOT/Modules/$mod/lib/load.sh"
  if [ ! -f "$mod_loader" ]; then
    echo "FAIL $mod — lib/load.sh missing"
  elif diff -q "$FORGE_ROOT/Core/lib/load.sh" "$mod_loader" >/dev/null 2>&1; then
    echo "PASS $mod — lib/load.sh in sync"
  else
    echo "WARN $mod — lib/load.sh differs from Core (re-sync needed)"
  fi
done
```

**If out of sync:** Copy `Core/lib/load.sh` to the module's `lib/load.sh`. They must be identical.

### 6. Rust Binaries

Three modules require compiled Rust binaries.

```bash
# forge-tlp binaries
for bin in safe-read blind-metadata tlp-guard; do
  test -f "$FORGE_ROOT/Modules/forge-tlp/target/release/$bin" \
    && echo "PASS forge-tlp/$bin" \
    || echo "FAIL forge-tlp/$bin — not built (run: cargo build --release --manifest-path Modules/forge-tlp/Cargo.toml)"
done

# forge-reflect binaries
for bin in reflect insight; do
  test -f "$FORGE_ROOT/Modules/forge-reflect/target/release/$bin" \
    && echo "PASS forge-reflect/$bin" \
    || echo "FAIL forge-reflect/$bin — not built"
done

# forge-journals binaries
test -f "$FORGE_ROOT/Modules/forge-journals/target/release/build-templates" \
  && echo "PASS forge-journals/build-templates" \
  || echo "FAIL forge-journals/build-templates — not built"
```

**If binaries are missing:** Run `./setup.sh` or build individually:
```bash
cargo build --release --manifest-path Modules/forge-tlp/Cargo.toml
cargo build --release --manifest-path Modules/forge-reflect/Cargo.toml
cargo build --release --manifest-path Modules/forge-journals/Cargo.toml
```

### 7. Hook Dispatch

Test that the dispatcher can process events without errors.

```bash
# Test SessionStart dispatch (should produce context output)
CLAUDE_PLUGIN_ROOT="$FORGE_ROOT" bash "$FORGE_ROOT/Core/bin/dispatch.sh" SessionStart < /dev/null
echo "SessionStart exit: $?"

# Test PreToolUse with a Read event (should exit 0 for non-TLP files)
echo '{"tool_name":"Read","tool_input":{"file_path":"/tmp/test.txt"}}' | \
  CLAUDE_PLUGIN_ROOT="$FORGE_ROOT" bash "$FORGE_ROOT/Core/bin/dispatch.sh" PreToolUse
echo "PreToolUse exit: $?"
```

**Exit code 0:** Event processed successfully (allow).
**Exit code 2:** A gate module blocked the action (expected for TLP-governed files).
**Exit code 1:** An error occurred in dispatch or a module script.

### 8. Skill Discovery

Skills registered in `plugin.json` must have valid SKILL.md files.

```bash
# Check registered skill directories
python3 -c "
import json
with open('$FORGE_ROOT/.claude-plugin/plugin.json') as f:
    p = json.load(f)
for s in p.get('skills', []):
    print(s)
"

# Verify each has a SKILL.md
for skill_dir in $(python3 -c "
import json
with open('$FORGE_ROOT/.claude-plugin/plugin.json') as f:
    p = json.load(f)
for s in p.get('skills', []):
    print(s)
"); do
  found=$(find "$FORGE_ROOT/$skill_dir" -name "SKILL.md" 2>/dev/null | head -1)
  if [ -n "$found" ]; then
    echo "PASS $skill_dir — $(basename "$(dirname "$found")")/SKILL.md"
  else
    echo "FAIL $skill_dir — no SKILL.md found"
  fi
done
```

**If SKILL.md is missing:** The skill won't appear in Claude Code's skill list. Check the skill directory structure — SKILL.md must be inside a subdirectory (e.g., `skills/ObsidianConventions/SKILL.md`).

### 9. Core Tests

Run the test suite for shared libraries.

```bash
bash "$FORGE_ROOT/Core/test.sh"
```

**If tests fail:** Read the FAIL output — it shows expected vs actual values. Common causes:
- Shared library changes not synced to all modules
- Config format changes not reflected in tests
- Frontmatter parsing edge cases

### 10. Rust Module Tests

```bash
cargo test --manifest-path "$FORGE_ROOT/Modules/forge-tlp/Cargo.toml" --quiet
cargo test --manifest-path "$FORGE_ROOT/Modules/forge-journals/Cargo.toml" --quiet
```

---

## Hook Event Reference

For debugging, these are the JSON payloads Claude Code sends to hooks via stdin:

| Event | Payload | Exit Codes |
|-------|---------|------------|
| SessionStart | `{}` | 0 = emit context |
| PreToolUse | `{"tool_name":"...", "tool_input":{...}}` | 0 = allow, 2 = block |
| PostToolUse | `{"tool_name":"...", "tool_input":{...}, "tool_output":"..."}` | 0 only |
| Stop | `{"stop_hook_active":true, "transcript_path":"..."}` | 0 = allow stop, 2 = block |
| PreCompact | `{}` | 0 = emit context |
| UserPromptSubmit | `{"prompt":"..."}` | 0 only |

## Module Event Subscriptions

From `forge.yaml` and each module's `module.yaml`:

| Module | Events | Mode |
|--------|--------|------|
| forge-obsidian | SessionStart | concatenate (emit context) |
| forge-steering | SessionStart | concatenate |
| forge-avatar | SessionStart | concatenate |
| forge-tlp | PreToolUse | gate (0=allow, 2=block) |
| forge-journals | PreToolUse | gate |
| forge-reflect | Stop, PreCompact | gate / concatenate |

---

## Common Failure Patterns

### "No output from SessionStart"
1. Check `forge.yaml` lists the module
2. Check module's `module.yaml` declares `SessionStart` in events
3. Check module's `hooks/session-start.sh` exists and is executable
4. Run the hook script directly: `FORGE_MODULE_ROOT=Modules/forge-obsidian FORGE_LIB=Core/lib bash Modules/forge-obsidian/hooks/session-start.sh < /dev/null`

### "TLP not blocking files"
1. Check forge-tlp is listed in `forge.yaml` (must come before forge-journals)
2. Check `.tlp` config exists in the vault root
3. Check the Rust binary is built: `ls Modules/forge-tlp/target/release/tlp-guard`
4. Test directly: `echo '{"tool_name":"Read","tool_input":{"file_path":"/path/to/file"}}' | Modules/forge-tlp/hooks/pre-tool-use.sh`

### "Skills not appearing in Claude Code"
1. Check `plugin.json` lists the skill directory in `skills` array
2. Check the skill directory contains a subdirectory with `SKILL.md`
3. Check SKILL.md has valid frontmatter (`name:` and `description:` fields)
4. Restart Claude Code session (skills are discovered at session start)

### "Rust binary build fails"
1. Check `rustc --version` and `cargo --version`
2. Check Cargo.toml exists: `ls Modules/<mod>/Cargo.toml`
3. Try verbose build: `cargo build --release --manifest-path Modules/<mod>/Cargo.toml 2>&1`
4. Check for missing system dependencies in error output

### "Module config not loading"
1. Check `_resolve_config()` order: `config.yaml` first, then `defaults.yaml`
2. Verify YAML syntax: `python3 -c "import yaml; yaml.safe_load(open('defaults.yaml'))"` (requires PyYAML)
3. Check `load.sh` is sourced correctly (standalone vs forge-core mode)
