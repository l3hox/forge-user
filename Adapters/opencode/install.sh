#!/usr/bin/env bash
# OpenCode adapter — generates AGENTS.md and .opencode/skills/ symlinks.
#
# Called by forge-update.sh. Sources adapter-common.sh for shared functions.
# Discovers skills, creates .opencode/skills/<lowercase-hyphen>/SKILL.md symlinks,
# and generates AGENTS.md at project root.

set -euo pipefail

FORGE_ROOT="${FORGE_ROOT:?install.sh: FORGE_ROOT must be set}"
source "$FORGE_ROOT/Core/lib/adapter-common.sh"

ADAPTER_DIR="$FORGE_ROOT/Adapters/opencode"
CONTENT_DIR="$(resolve_content_dir)"
BODY="$(assemble_body "$CONTENT_DIR")"
SYSTEM="$(collect_system_defaults)"

# --- PascalCase to lowercase-hyphenated ---
# DailyPlan → daily-plan, ObsidianConventions → obsidian-conventions
to_opencode_name() {
  # PascalCase → lowercase-hyphenated (portable, no GNU sed)
  # DailyPlan → daily-plan, TLP → tlp, ObsidianBase → obsidian-base
  python3 -c "
import re, sys
name = sys.argv[1]
# Handle transitions: lowercase→uppercase and acronym→word boundary
result = re.sub(r'([a-z])([A-Z])', r'\1-\2', name)
result = re.sub(r'([A-Z]+)([A-Z][a-z])', r'\1-\2', result)
print(result.lower())
" "$1"
}

# --- Create .opencode/skills/ symlinks ---
OPENCODE_DIR="$FORGE_ROOT/.opencode"
SKILLS_DIR="$OPENCODE_DIR/skills"

# Clean previous generated skills
if [ -d "$SKILLS_DIR" ]; then
  command rm -rf "$SKILLS_DIR"
fi
mkdir -p "$SKILLS_DIR"

skill_count=0
skill_catalog=""

while IFS=$'\t' read -r rel_dir skill_name; do
  oc_name=$(to_opencode_name "$skill_name")
  target_dir="$SKILLS_DIR/$oc_name"
  mkdir -p "$target_dir"

  # Source SKILL.md (absolute path)
  source_skill="$FORGE_ROOT/${rel_dir#./}/$skill_name/SKILL.md"

  # Create relative symlink
  # From .opencode/skills/<name>/SKILL.md → ../../../<rel_dir>/<SkillName>/SKILL.md
  local_rel=$(python3 -c "import os.path; print(os.path.relpath('$source_skill', '$target_dir'))")
  ln -sf "$local_rel" "$target_dir/SKILL.md"

  # Also symlink any companion files (operations, Hook.md, etc.)
  for companion in "$FORGE_ROOT/${rel_dir#./}/$skill_name"/*; do
    [ -f "$companion" ] || continue
    [ "$(basename "$companion")" = "SKILL.md" ] && continue
    comp_rel=$(python3 -c "import os.path; print(os.path.relpath('$companion', '$target_dir'))")
    ln -sf "$comp_rel" "$target_dir/$(basename "$companion")"
  done

  # Parse description for skill catalog
  desc=$(awk '/^---$/{if(n++)exit;next} n && /^description:/{sub(/^description:[[:space:]]*/, ""); gsub(/^["'"'"']|["'"'"']$/, ""); print; exit}' "$source_skill")
  if [ ${#desc} -gt 80 ]; then
    desc="${desc:0:77}..."
  fi
  skill_catalog+="| \`$oc_name\` | $desc |"$'\n'
  skill_count=$((skill_count + 1))
done < <(discover_skills)

echo "  symlinked $skill_count skills to .opencode/skills/"

# --- Generate AGENTS.md at project root ---
cat > "$FORGE_ROOT/AGENTS.md" <<ENDOFFILE
$HEADER

# Forge Agent

$BODY

$SYSTEM
## Skills

$skill_count skills available via \`/skill-name\`. Run \`/skills\` to list all.

| Skill | Description |
|-------|-------------|
$skill_catalog
## Hooks

This project uses Forge modules dispatched via \`Core/bin/dispatch\`. Available hooks:
- **SessionStart** — loads identity, preferences, goals, conventions, steering
- **PreToolUse** — TLP file access control, journal template building
- **Stop** / **PreCompact** — session reflection enforcement

Set \`FORGE_DISPATCH\` to the path of \`Core/bin/dispatch\` for hook integration.

## Build & Test

Mixed Rust + Shell + Markdown codebase. No workspace — each crate has its own \`Cargo.toml\`.

\`\`\`bash
make install                  # Build all Rust crates + symlink binaries to ~/.local/bin
make test                     # Run all tests (5 crates sequentially)
make check                    # Dry-run audit: prerequisites, binaries, modules, skills
make deps                     # Install prerequisites (cargo via rustup, gh CLI)
make clean                    # cargo clean all crates
\`\`\`

### Single crate / single test

\`\`\`bash
cargo test --manifest-path Core/Cargo.toml                          # One crate
cargo test --manifest-path Modules/forge-tlp/Cargo.toml             # One crate
cargo test --manifest-path Modules/forge-tlp/Cargo.toml test_name   # One test by name
cargo test --manifest-path Modules/forge-tlp/Cargo.toml --test safe_read  # One integration test file
cargo test --manifest-path Modules/forge-tlp/Cargo.toml tlp::tests  # One module's unit tests
\`\`\`

### Lint (must pass clean)

\`\`\`bash
cargo clippy --manifest-path Core/Cargo.toml -- -D warnings
cargo fmt --manifest-path Core/Cargo.toml --check
\`\`\`

### Produced binaries

| Crate | Binaries |
|-------|----------|
| forge-core | \`yaml\`, \`dispatch\` |
| forge-tlp | \`safe-read\`, \`safe-write\`, \`blind-metadata\`, \`tlp-guard\` |
| forge-reflect | \`reflect\`, \`insight\`, \`surface\` |
| forge-journals | \`build-templates\` |
| forge-obsidian | \`obsidian-base\` |

## Code Style

### Rust

- **Edition 2021**, \`unsafe\` code is **forbidden** (\`unsafe_code = "forbid"\`)
- **Clippy pedantic** enabled (\`clippy::all\` + \`clippy::pedantic\` = warn). Must pass \`cargo clippy -- -D warnings\`.
- Allowed pedantic lints: \`module_name_repetitions\`, \`must_use_candidate\`, \`missing_errors_doc\`, \`missing_panics_doc\`
- **Max line width**: 100 (rustfmt)
- **Release profile**: \`strip = true\`, \`lto = true\`
- **Error handling**: \`Result<T, String>\` and \`Option<T>\` — no \`anyhow\`/\`thiserror\`
- **Minimal deps**: no async, no \`clap\`, no heavy frameworks. \`serde\` + \`regex\` + \`serde_yaml\` cover most needs.
- **Naming**: PascalCase structs/enums, snake_case functions, SCREAMING_SNAKE constants, kebab-case binary names
- **Module pattern**: \`mod.rs\` for implementation + sibling \`tests.rs\` (referenced via \`#[cfg(test)] mod tests;\` at bottom)
- **Lazy regex**: use \`OnceLock\` (no \`lazy_static\` or \`once_cell\`)
- **Imports**: crate-local first, then external crates, then \`std::\`
- **Config structs**: \`#[derive(Debug, Clone, Deserialize)]\` with \`#[serde(default)]\` for optional fields
- **Integration tests**: \`assert_cmd\` + \`predicates\` + \`tempfile\`. Fixtures via \`include_str!\`

### Shell

- \`#!/usr/bin/env bash\` + \`set -euo pipefail\`
- Double-quote all variables: \`"\$VAR"\`, not \`\$VAR\`
- Use \`command cp\`, \`command rm\`, \`command mv\` — never bare (macOS aliases add \`-i\`)
- Use \`builtin cd\` — the environment's \`cd\` is intercepted by enhancd
- Functions: snake_case. Arguments: positional with \`local\` declarations
- Shell is **interim** — proven features should graduate to Rust
- \`shellcheck\` clean (submodules have pre-commit hooks for this)

### Markdown

- Obsidian-compatible: YAML frontmatter, wikilinks (\`[[Name]]\`) for cross-references
- Use \`keywords\` (wikilinks array) for topics — never \`tags\` (reserved for system/structural use)
- Skills: PascalCase directory name, \`SKILL.md\` with \`name:\`/\`description:\` frontmatter
- \`USE WHEN\` in skill descriptions controls lazy loading triggers

### Git

- **Conventional Commits**: \`<type>: <lowercase description>\` — no scope, no trailing period
- Types: \`feat:\`, \`fix:\`, \`docs:\`, \`refactor:\`, \`chore:\`, \`release prep:\`
- **No AI Co-Authored-By trailers** — enforced by commit-msg hook (strips Anthropic, OpenAI, GitHub Copilot, Claude, GPT, Cursor patterns)

## Path Resolution

Vault and memory paths are resolved from configuration:

\`\`\`yaml
# config.yaml (gitignored)
user:
  root: Vaults/Personal    # vault root, relative to project root

# defaults.yaml (committed)
shared:
  memory:
    insights: Orchestration/Memory/Insights    # relative to user.root
    imperatives: Orchestration/Memory/Imperatives
    ideas: Orchestration/Memory/Ideas
  journal:
    daily: Resources/Journals/Daily/YYYY/MM/YYYY-MM-DD.md
  backlog: Orchestration/Backlog.md
\`\`\`

Resolve absolute paths as: \`<project_root>/<user.root>/<shared.memory.insights>\`.
ENDOFFILE
echo "  wrote AGENTS.md (project root)"

# --- Also keep a copy in Adapters/ for reference ---
command cp "$FORGE_ROOT/AGENTS.md" "$ADAPTER_DIR/AGENTS.md"
echo "  wrote opencode/AGENTS.md"
