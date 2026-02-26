# Forge — Verification

> **For AI agents**: Complete this checklist after installation. Every section must pass before declaring Forge operational.

## Quick check

```bash
make check    # prerequisites, binaries, modules
make test     # all Rust test suites
```

## Prerequisites

```bash
cargo --version      # Rust toolchain
python3 --version    # URL encoding, JSON processing
git --version        # Version control + submodules
```

## Submodules initialized

```bash
ls Modules/forge-tlp/Cargo.toml       # must exist
ls Modules/forge-reflect/Cargo.toml   # must exist
ls Modules/forge-journals/Cargo.toml  # must exist
ls Modules/forge-obsidian/Cargo.toml  # must exist
```

If any are missing: `git submodule update --init --recursive`

## Binaries installed

```bash
command -v yaml             # Core — YAML CLI
command -v dispatch         # Core — hook dispatcher
command -v safe-read        # forge-tlp — AMBER file reader
command -v blind-metadata   # forge-tlp — frontmatter ops
command -v tlp-guard        # forge-tlp — PreToolUse gate
command -v reflect          # forge-reflect — session reflection
command -v insight          # forge-reflect — insight checker
command -v surface          # forge-reflect — SessionStart digest
command -v build-templates  # forge-journals — template merging
command -v obsidian-base    # forge-obsidian — Base file resolver
```

If any are missing: `make install`

## Hook dispatch

```bash
# Dispatcher resolves forge root and finds modules
echo '{}' | dispatch SessionStart
# Should emit context from forge-obsidian, forge-steering, forge-avatar
```

## Plugin discovery

```bash
test -f .claude-plugin/plugin.json && echo "plugin.json present"
# Verify skills are listed:
python3 -c "import json; d=json.load(open('.claude-plugin/plugin.json')); print('\n'.join(d.get('skills',[])))"
```

## Codex/OpenCode discovery

```bash
bash Modules/forge-core/bin/forge-update.sh --platform opencode
bash Modules/forge-core/bin/forge-update.sh --platform codex
test -f AGENTS.md && echo "AGENTS.md present"
test -d .opencode/skills && echo ".opencode/skills present"
test -d ~/.codex/skills && echo "~/.codex/skills present"
bash Modules/forge-core/bin/list-skills.sh | tail -1
# Expected: "N skills discovered" where N > 0
```

## Module tests

```bash
cargo test --manifest-path Modules/forge-core/Cargo.toml      # yaml, dispatch, project
cargo test --manifest-path Modules/forge-tlp/Cargo.toml       # safe-read, tlp-guard, blind-metadata
cargo test --manifest-path Modules/forge-journals/Cargo.toml  # build-templates
cargo test --manifest-path Modules/forge-reflect/Cargo.toml   # config, surface, transcript, prompt
cargo test --manifest-path Modules/forge-obsidian/Cargo.toml  # base, eval, note, vault
```

## Security tools

```bash
command -v shellcheck       # shell linting
command -v semgrep          # OWASP static analysis
command -v trufflehog       # secret validation
command -v bandit           # Python security linting
```

If any are missing: `make deps`

### Destructive command protection (safety-net)

```bash
# Option 1: npx available — full diagnostic
npx cc-safety-net doctor

# Option 2: safe dry-run analysis (no execution)
npx cc-safety-net explain "git reset --hard"

# Option 3: npx not available — verify Claude Code plugin is installed
claude plugin list 2>/dev/null | grep -i safety

# Option 4: verify forge audit integration
make check | grep -A5 "Security Tools"
```

Expected: `doctor` reports all checks passing, or plugin appears in the installed list.

## Expected results

- All prerequisites present (cargo, python3, git)
- All 6 submodules initialized with Cargo.toml or module.yaml
- All 10 binaries in PATH via `~/.local/bin`
- Hook dispatch emits SessionStart context
- `plugin.json` lists skill directories for all active modules
- `AGENTS.md`, `.opencode/skills/`, and `~/.codex/skills/` exist for Codex/OpenCode workflows
- `list-skills.sh` reports a positive discovered skill count
- All Rust test suites pass (200+ tests across 5 modules)
- Security tools present (shellcheck, semgrep, trufflehog, bandit)
- safety-net installed and `doctor` passes (or plugin listed)
