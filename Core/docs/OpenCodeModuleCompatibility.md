# OpenCode Module Compatibility

Guide for writing Forge modules that work cleanly with OpenCode.

## Compatibility Goal

An OpenCode-compatible module must:
- expose usable skills in OpenCode (via the adapter's symlink mechanism)
- use tool-agnostic environment variables (`FORGE_MODULE_ROOT`) with fallbacks
- degrade gracefully when provider-specific hooks are unavailable
- pass standard Forge verification (`make check`, module tests, clippy, fmt)

## Required Module Shape

Use the standard Forge module layout:
- `module.yaml`
- `skills/<SkillName>/SKILL.md`
- optional `hooks/` scripts for providers that support hook dispatch
- optional Rust binaries in `src/bin/` with shell wrappers in `bin/`

OpenCode consumes skills via the OpenCode adapter, which syncs them into:
- `.opencode/skills/<kebab-case-name>/SKILL.md`

Modules with lifecycle hooks (`SessionStart`, `Stop`, `PreCompact`) additionally
need a TypeScript plugin adapter at `.opencode/plugins/<module-name>.ts`.

## Event Mapping

OpenCode's plugin system is event-based (TypeScript), not hook-based (shell stdin/stdout).
The Rust binaries remain the same — a thin TypeScript adapter bridges them.

| Forge Event | OpenCode Event | Capabilities | Limitations |
|-------------|----------------|--------------|-------------|
| `SessionStart` | `session.created` | Run binary, show output | Cannot inject into system prompt; TUI toast only |
| `Stop` | `session.idle` | Run binary, show warnings | Cannot block exit; non-blocking toast only |
| `PreCompact` | `experimental.session.compacting` | Run binary, inject context | Push into `output.context` array |
| `PreToolUse` | No equivalent | N/A | Use skills for equivalent behavior |

### Key Differences from Claude Code

1. **No blocking**: OpenCode has no mechanism to prevent session exit. Stop hooks
   that produce `{"decision":"block","reason":"..."}` degrade to warning toasts.
2. **No system prompt injection**: SessionStart output cannot be prepended to the
   conversation context. It appears as a TUI notification only.
3. **No transcript access**: OpenCode does not expose session transcript files.
   Transcript-dependent analysis (insight counting, substantiality checks) will
   skip when `transcript_path` is empty.
4. **TypeScript plugins**: OpenCode plugins must be JavaScript or TypeScript modules.
   The adapter is a thin shell (~60-80 lines) that invokes Rust binaries via Bun's
   `$` shell API.

## Skill Authoring Rules for OpenCode

1. Keep frontmatter canonical:
   - `name: SkillName`
   - `description: ... USE WHEN ...`

2. Avoid hard dependency on Claude-only primitives.
   - If a flow says `MUST use AskUserQuestion`, include a fallback:
     numbered options in plain chat with equivalent decision gates.

3. Use tool-agnostic environment resolution in command snippets:
   - prefer `FORGE_MODULE_ROOT`
   - fallback `CLAUDE_PLUGIN_ROOT`
   - DCI lines: `!`\``"${FORGE_MODULE_ROOT:-${CLAUDE_PLUGIN_ROOT:-.}}/hooks/skill-load.sh" 2>/dev/null`\`

4. Skill naming:
   - Source directory: PascalCase (`DailyPlan`, `InsightCheck`)
   - The adapter converts to kebab-case automatically (`daily-plan`, `insight-check`)
   - OpenCode validates: lowercase alphanumeric, single hyphen separators, 1-64 chars

## Environment Variable Contract

Binaries and hook scripts must resolve the module root via this fallback chain:

| Priority | Variable | Set by |
|----------|----------|--------|
| 1 | `FORGE_MODULE_ROOT` | forge-core dispatcher, opencode plugin adapter |
| 2 | `CLAUDE_PLUGIN_ROOT` | Claude Code runtime |
| 3 | Self-discovery | Script derives from its own `dirname` |

**Rust** (`Config::load()` or equivalent):
```rust
let module_root = std::env::var("FORGE_MODULE_ROOT")
    .or_else(|_| std::env::var("CLAUDE_PLUGIN_ROOT"));
```

**Shell** (hook scripts, `_build.sh`):
```bash
MODULE_ROOT="${FORGE_MODULE_ROOT:-${CLAUDE_PLUGIN_ROOT:-$(builtin cd "$(dirname "$0")/.." && pwd)}}"
export FORGE_MODULE_ROOT="$MODULE_ROOT"
```

## Plugin Adapter Requirements

When creating `.opencode/plugins/<module>.ts`:

1. Import `Plugin` type from `@opencode-ai/plugin`.
2. Set `FORGE_MODULE_ROOT` when invoking binaries.
3. Auto-build binaries via `cargo build --release` on first use if missing.
4. Handle subprocess failures gracefully — return empty string, never throw.
5. For Stop hooks: parse stdout JSON, check `decision === "block"`, emit warning toast.
6. For PreCompact hooks: parse stdout JSON, push `additionalContext` into `output.context`.
7. For SessionStart hooks: emit raw text output as info toast.

The adapter must NOT:
- Duplicate the skill symlink mechanism (that's `install.sh`'s job)
- Assume transcript files are available
- Block or reject session exit

## Verification Checklist

Run:

```bash
make check
cargo test --manifest-path Modules/<module>/Cargo.toml
cargo clippy --manifest-path Modules/<module>/Cargo.toml -- -D warnings
cargo fmt --manifest-path Modules/<module>/Cargo.toml --check
bash Core/bin/forge-update.sh --platform opencode
bash Core/bin/list-skills.sh
```

Then verify:
- Skills exist under `.opencode/skills/`
- No dangling symlinks:

```bash
find .opencode/skills -type l ! -exec test -e {} \; -print
```

- If module has lifecycle hooks: `.opencode/plugins/<module>.ts` exists
- Plugin adapter invokes all declared event binaries

## Common Failure Modes

1. **Hardcoded `CLAUDE_PLUGIN_ROOT`**
   - cause: env var not using fallback chain
   - fix: add `FORGE_MODULE_ROOT` as first candidate

2. **Clippy drift**
   - cause: new pedantic lints introduced by Rust toolchain updates
   - fix: run clippy regularly, not just at release time

3. **Missing toast on session start**
   - cause: binary output is empty (vault content not accessible from cwd)
   - fix: ensure `surface` or equivalent resolves user root correctly

4. **Transcript analysis skipped**
   - cause: opencode does not expose transcript files
   - expected: binaries should skip gracefully when transcript_path is empty

5. **Stop hook appears to do nothing**
   - cause: session.idle fires after session ends, toast may not be visible
   - expected: this is a known limitation of the opencode event model
