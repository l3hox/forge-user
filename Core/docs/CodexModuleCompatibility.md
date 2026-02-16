# Codex Module Compatibility

Guide for writing Forge modules that work cleanly with Codex.

## Compatibility Goal

A Codex-compatible module must:
- expose usable skills in Codex
- avoid breaking Codex startup/config parsing
- degrade gracefully when provider-specific hooks are unavailable
- pass standard Forge verification (`make check`, module tests)

## Required Module Shape

Use the standard Forge module layout:
- `module.yaml`
- `skills/<SkillName>/SKILL.md`
- optional `hooks/` scripts for providers that support hook dispatch
- optional Rust binaries in `src/bin/` with shell wrappers in `bin/`

Codex consumes skills via the Codex adapter, which syncs them into:
- `$CODEX_HOME/skills/<skill-name>/SKILL.md`

## Scaffold Outputs

When scaffolding Codex compatibility, generate or update:
- module skill files with valid `name`/`description` frontmatter
- portable runtime instructions (Claude-specific requirement + non-Claude fallback)
- module `VERIFY.md` checks for Codex adapter sync and dangling symlink detection
- adapter-safe behavior if touching `Adapters/codex/install.sh`

## Skill Authoring Rules for Codex

1. Keep frontmatter canonical:
- `name: SkillName`
- `description: ... USE WHEN ...`

2. Avoid hard dependency on Claude-only primitives.
- If a flow says `MUST use AskUserQuestion`, include a fallback:
  numbered options in plain chat with equivalent decision gates.

3. Use tool-agnostic environment resolution in command snippets:
- prefer `FORGE_MODULE_ROOT`
- fallback `CLAUDE_PLUGIN_ROOT`

## Runtime and Hook Constraints

Codex currently relies on the skills/AGENTS workflow in this repo.
Do not write undocumented Codex config hook keys into `config.toml`.
Invalid keys can prevent Codex from loading config.

If your module behavior depends on lifecycle hooks (`SessionStart`, `Stop`,
`PreCompact`), ensure:
- core functionality is still available through explicit skill usage
- hook-dependent behavior is documented as provider-specific

## Adapter Requirements

When updating `Adapters/codex/install.sh`:
- only manage directories containing `.forge-source`
- clear managed symlinks before relinking companion files
- never modify unmanaged user directories
- keep operation idempotent across repeated updates

## Verification Checklist

Run:

```bash
make check
cargo test --manifest-path Modules/<module>/Cargo.toml
bash Core/bin/forge-update.sh --platform codex
bash Core/bin/list-skills.sh
```

Then verify:
- skills exist under `$CODEX_HOME/skills`
- no dangling symlinks:

```bash
find "$CODEX_HOME/skills" -type l ! -exec test -e {} \; -print
```

- Codex still parses config:

```bash
codex --help
```

## Common Failure Modes

1. Stale companion symlink
- cause: relinking without cleanup
- fix: remove existing managed symlinks in target dir before relinking

2. Codex config parse error
- cause: writing unsupported nested keys to `config.toml`
- fix: remove legacy managed block and avoid undocumented keys

3. Claude-only interaction contract
- cause: mandatory use of unavailable tool primitives
- fix: preserve strict contract plus fallback behavior for non-Claude runtimes
