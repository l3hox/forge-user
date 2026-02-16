# GEMINI.md

This file provides instructional context for the Gemini AI agent when working with the **Forge Framework** codebase.

## Project Overview

**Forge-core** is a modular framework for maintaining AI session context as plain markdown files. It allows users to write their identity, preferences, and goals once and generate platform-specific configurations for various AI coding tools (Claude Code, Cursor, Copilot, etc.).

### Architecture: Three-Layer Concerns
Forge follows a three-layer architecture for organizing AI context:
1.  **Identity Layer (`forge-avatar`):** Who the user is (goals, preferences, self-knowledge).
2.  **Behaviour Layer (Modules):** How the AI should behave (steering rules, access control, vault conventions).
3.  **Knowledge Layer (Vault + Skills):** What the AI knows (accumulated insights, imperatives, and operational capabilities).

### Core Components
- **Core (Rust):** Contains the `yaml` utility and `dispatch` hook runner.
- **Modules (Git Submodules):** Functional units providing behavior (TLP, Journals, Reflect, Obsidian).
- **Adapters (Generated):** Platform-specific configuration files (never edit directly).
- **Vaults (Obsidian):** The user's external knowledge base and orchestration control plane.

## Building and Running

The project uses a `Makefile` for primary build and installation tasks.

### Key Commands
- `make deps`: Install prerequisites (Rust toolchain, gh CLI).
- `make build`: Compile all Rust binaries (Core and Modules).
- `make install`: Build and symlink all binaries to `~/.local/bin`.
- `make test`: Run all Rust tests across Core and Modules.
- `make check`: Run a diagnostic audit of prerequisites, binaries, and modules.
- `bash Core/bin/forge-update.sh`: Regenerate platform-specific adapter configs.
- `bash Core/bin/forge-init.sh`: Initialize Forge for a specific platform.

### Binaries
| Binary | Source Module | Purpose |
| :--- | :--- | :--- |
| `yaml` | `forge-core` | YAML CLI utility |
| `dispatch` | `forge-core` | Hook dispatcher |
| `safe-read` | `forge-tlp` | TLP-aware file reader (redacts RED/AMBER) |
| `safe-write` | `forge-tlp` | TLP-aware file writer |
| `reflect` | `forge-reflect` | Session reflection tool |
| `surface` | `forge-reflect` | Session digest generator |

## Development Conventions

### Shell Usage
**Crucial:** This environment uses shell aliases that can break non-interactive tool calls. Always bypass aliases by using `command` for external programs or `builtin` for shell builtins.
- Instead of `cd DIR`, use `builtin cd DIR`.
- Instead of `cp`, `mv`, or `rm`, use `command cp`, `command mv`, or `command rm`.

### TLP (Traffic Light Protocol)
Respect file access control levels defined in `.tlp` files or frontmatter.
- **RED:** Blocked access. Use `blind-metadata` for frontmatter-only edits.
- **AMBER:** Use `safe-read` to read and `safe-write` to edit.
- **GREEN/CLEAR:** Open access.

### Memory & Learning
Every substantial learning must be persisted in the vault:
- **Insights:** Factual findings captured in `Memory/Insights/`.
- **Imperatives:** Decisions and their rationale in `Memory/Imperatives/`.
- **Ideas:** Potential future proposals in `Memory/Ideas/`.
- **Instruction:** Every `★ Insight` block output by the AI must be saved as a file in `Memory/Insights/`.

### Configuration
- `defaults.yaml`: Committed project-level defaults.
- `config.yaml`: Local, gitignored user overrides (e.g., `user.root` for vault path).
- Precedence: `config.yaml` > `defaults.yaml` shared > module `defaults.yaml`.

### Wikilinks
Resolve `[[Name]]` by searching for `**/Name.md` in the project or vault. Follow links only when relevant to the current task.

### Backlog Management
Maintain `Orchestration/Backlog.md` using Obsidian Tasks format. Group tasks by priority (High, Medium, Low). Update during sessions as tasks are identified or completed.
