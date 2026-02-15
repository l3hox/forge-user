# Contributing

## Creating a Skill

The fastest way to add capabilities to Forge. Use `/CreateSkill` for guided creation, or create manually:

```
skills/MySkill/
└── SKILL.md
```

```markdown
---
name: MySkill
description: Brief purpose. USE WHEN trigger words or situations.
---

# MySkill

Instructions for the AI when this skill activates.
```

- `USE WHEN` in the description controls when the AI loads the full body
- Lines starting with `` !` `` are DCI (Dynamic Context Injection) — executed at skill-load time
- See [Architecture.md](Core/docs/Architecture.md#dci-dynamic-context-injection) for DCI details

## Creating a Module

Modules are git submodules under `Modules/`. Each follows the [Module Standard](Core/docs/Architecture.md#module-standard):

```
module-name/
├── module.yaml              # name, version, events
├── defaults.yaml            # shipped defaults (config paths, metadata mapping)
├── config.yaml              # gitignored user override
├── src/SYSTEM.md            # system content (Tier 2)
├── hooks/
│   ├── hooks.json           # standalone hook registration
│   └── <event>.sh           # hook scripts
├── skills/                  # skill directories
├── lib/load.sh              # content loader (standalone fallback)
└── .claude-plugin/plugin.json  # standalone plugin discovery
```

To integrate with forge-core:

1. Add to `defaults.yaml` modules list
2. Run `bash Core/bin/forge-update.sh` to regenerate plugin.json
3. Restart Claude Code

## Testing

```bash
make test                                                    # all modules
cargo test --manifest-path Core/Cargo.toml                   # core only
cargo test --manifest-path Modules/forge-tlp/Cargo.toml      # specific module
```

## Code Style

- **Rust**: `cargo fmt` + `cargo clippy`
- **Shell**: interim only — prefer Rust for new tools. Use `set -euo pipefail`, quote variables, use `command` prefix for aliased commands.
- **Markdown**: Obsidian-compatible. Wikilinks for cross-references, YAML frontmatter, `keywords` (not tags) for topics.
