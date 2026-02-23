# Gemini Compatibility

Specialized guidance for using the Forge Framework with the Gemini AI agent and CLI.

## Overview

Gemini CLI differs from Claude Code in its skill discovery and context injection patterns. This document outlines how to ensure your modules and skills work seamlessly in both environments.

## Skill Registration

Gemini CLI discovers skills by looking for `SKILL.md` files in `.gemini/skills/<SkillName>/`.

The Forge Gemini adapter (`Adapters/gemini/install.sh`) automates this by creating symlinks from your module or vault skill directories to the `.gemini/skills/` directory.

### Portability Pattern

When authoring skills, avoid hardcoding paths. Use the following environment variables which are standard across Forge modules:

- `FORGE_ROOT`: The project root directory.
- `FORGE_USER_ROOT`: The user's vault root directory.
- `CLAUDE_PLUGIN_ROOT`: Compatibility alias for `FORGE_ROOT` used by many older modules.

## Dynamic Context Injection (DCI)

Gemini CLI supports executing shell commands within a prompt context (DCI). 

### DCI Command Template

For scripts that need to work in both Claude Code and Gemini, use absolute paths resolved from project roots:

```bash
# In SKILL.md
!bash "${CLAUDE_PLUGIN_ROOT}/Modules/forge-reflect/hooks/skill-load.sh" 2>/dev/null
```

## Environment Isolation

Gemini CLI may not export all environment variables by default. Forge's `Core/bin/paths.sh` utility is designed to bootstrap the environment inside any tool call:

```bash
eval "$(bash Core/bin/paths.sh)"
```

## Visual Hierarchy

Gemini correctly renders Unicode markers. Use them in your digests and reports to improve readability:
- ★ Insight
- ─ Separators
- 📌 Pin/Highlight

## Module Development

See `Modules/forge-core/skills/BuildModule/Gemini.md` for guidance on building Gemini-optimized modules.
