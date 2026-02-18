---
name: BuildAgent
description: "Create, validate, or audit agent definitions. USE WHEN create agent, new agent, build agent, scaffold agent, validate agent, audit agents, agent conventions, agent frontmatter."
argument-hint: "[agent name or description of the agent's role]"
---

# BuildAgent

Scaffold, validate, and audit agent markdown files following Forge conventions. Agents are markdown files with `claude.*` frontmatter that deploy to `~/.claude/agents/` via sync-agents.sh.

## Workflow Routing

| Workflow | Trigger | Section |
|----------|---------|---------|
| **Create** | "create agent", "new agent", "build agent" | [Create Workflow](#create-workflow) |
| **Validate** | "validate agent", "check agent" | [Validate Workflow](#validate-workflow) |
| **Audit** | "audit agents", "check all agents" | [Audit Workflow](#audit-workflow) |

## Agent Conventions

### Naming

All agent identifiers use **PascalCase** with no spaces, hyphens, or abbreviations:

| Field | Format | Example |
|-------|--------|---------|
| `claude.name` | PascalCase | `SecurityArchitect` |
| Source filename | PascalCase.md | `SecurityArchitect.md` |
| Deployed filename | PascalCase.md | `~/.claude/agents/SecurityArchitect.md` |
| Task subagent_type | PascalCase | `subagent_type: "SecurityArchitect"` |

Rules:
- No spaces: `GameMaster` not `Game Master`
- No hyphens: `SecurityArchitect` not `security-architect`
- No abbreviations: `DocumentationWriter` not `DocWriter`
- Compound terms keep internal caps: `DevOps` stays `DevOps`
- Single words capitalize first letter: `Ghostwriter`, `Opponent`
- Group prefixes allowed: `Art*`, `Music*`, `Daily*`

### Where Agents Live

| Location | Purpose |
|----------|---------|
| `Vaults/Personal/Orchestration/Agents/` | Personal agents (general-purpose tools) |
| `Vaults/Leviathan/Orchestration/Agents/` | Campaign agents (D&D, Leviathan-specific) |
| `Modules/forge-*/agents/` | Module agents (shipped with a module, e.g., council specialists) |

Agent `claude.name` must be **unique across all locations** — sync overwrites by name.

### Frontmatter

Vault agents use full Obsidian frontmatter. Module agents use a minimal subset.

**Vault agent frontmatter (full):**
```yaml
---
title: AgentName
aliases: []
tags:
keywords:
  - "[[Domain]]"
description: One-line summary of what the agent does
collection: "[[Agents]]"
icon:
image:
cssclasses:
created: YYYY-MM-DD
updated: YYYY-MM-DD
related:
upstream:
claude.name: AgentName
claude.model: sonnet
claude.description: "Description for Claude Code routing. USE WHEN trigger phrases."
claude.tools: Read, Grep, Glob, Bash
---
```

**Module agent frontmatter (minimal):**
```yaml
---
title: AgentName
description: One-line summary
claude.name: AgentName
claude.model: sonnet
claude.description: "Description for Claude Code routing."
claude.tools: Read, Grep, Glob, Bash
---
```

**Field reference:**

| Field | Required | Values | Notes |
|-------|----------|--------|-------|
| `claude.name` | Yes | PascalCase | Deployed filename, must be unique |
| `claude.model` | No | opus, sonnet, haiku | Default: sonnet |
| `claude.description` | Yes | String | Falls back to `description:` if missing. Include USE WHEN for routing. |
| `claude.tools` | No | Comma-separated | Omit for all tools. Restrict for read-only agents. |

**Model selection guide:**

| Model | Use for | Cost |
|-------|---------|------|
| opus | Deep reasoning, critical decisions, creative work | High |
| sonnet | Implementation, analysis, most specialist work | Medium |
| haiku | Simple retrieval, documentation review, search tasks | Low |

### Body Structure

```markdown
> One-line summary of role and scope. Clarify what this agent handles and what it delegates.

## Role

2-3 sentences. Who is this agent? What perspective does it bring? Who else handles adjacent concerns?

## Expertise

- Domain 1
- Domain 2
- Domain 3
- Domain 4
- Domain 5

## Instructions

### When Reviewing Code (or contextual heading)

Numbered steps. Concrete, actionable, ordered.

### When Designing or Planning (or contextual heading)

Numbered steps for alternative modes.

## Output Format

Structured template for findings. Use markdown with clear section headings.

## Constraints

- Stay focused on [domain] — don't review [other domains]
- Reference specific files and line numbers
- If nothing relevant found, report that and stand down
- Communicate findings to the team lead via SendMessage when done
```

**Body guidelines:**
- Lead with a blockquote summary (`> ...`) — this is the agent's elevator pitch. End with "Shipped with forge-{module}." for module agents.
- Keep Role to 2-3 sentences. Don't pad with generic filler.
- Expertise should be 4-6 concrete domains, not abstract qualities
- Instructions should be numbered, actionable, in priority order
- Output Format gives the agent a consistent structure for responses
- Constraints define scope boundaries and communication expectations
- Total body: 50-80 lines is the sweet spot. Under 40 is too thin, over 100 is bloated.

**Mandatory constraint clauses:**
- **Honesty clause** (all agents): "If the [domain] is solid, say so -- don't invent problems. Every critique must include a concrete suggestion."
- **Team communication clause** (council/team agents): "Communicate findings to the team lead via SendMessage when done."

**Example data rule:** All examples in agent body must use synthetic data (Jane Doe, jdoe@example.com, Acme Corp). Never use real PII -- agent files deploy to public repos and multiple local directories.

### Module Agent Deployment

Module agents (in `Modules/forge-*/agents/`) are deployed by `install-agents.sh` with these conventions:

- **synced-from header**: Every deployed agent gets `# synced-from: OriginalFilename.md` after the frontmatter. This tracks provenance and protects user-created agents from being overwritten.
- **defaults.yaml authority**: In multi-provider modules, `defaults.yaml` is authoritative for model tiers and tool assignments. Agent frontmatter provides the baseline; sidecar overrides win at deploy time. When auditing, compare deployed output against defaults.yaml, not frontmatter.
- **Semantic model tiers**: Use `fast` (→sonnet/gemini-2.0-flash) and `strong` (→opus/gemini-2.5-pro) in frontmatter. Provider-specific resolution happens at deploy time.
- **Tool mapping**: Claude tools are automatically mapped to provider equivalents (Read→read_file, Write→write_file, Edit→replace, Bash→run_shell_command, etc.).

---

## Create Workflow

### Step 1: Understand the agent

Determine:
1. What role does this agent fill?
2. What domain expertise does it need?
3. Is it standalone or part of a team (like council)?
4. What tools does it need? (Read-only? Full access?)
5. What model tier? (opus for reasoning, sonnet for work, haiku for retrieval)

If unclear, ask using AskUserQuestion.

### Step 2: Choose the location

| Scenario | Location |
|----------|----------|
| General-purpose personal tool | `Vaults/Personal/Orchestration/Agents/` |
| Campaign/Leviathan-specific | `Vaults/Leviathan/Orchestration/Agents/` |
| Part of a forge module | `Modules/forge-<module>/agents/` |

### Step 3: Check for naming conflicts

```bash
ls ~/.claude/agents/ | grep -i "<proposed-name>" || echo "Name available"
```

The name must be unique across all source directories.

### Step 4: Write the agent file

Follow the frontmatter and body structure from [Agent Conventions](#agent-conventions).

Write the file using the Write tool.

### Step 5: Deploy

For vault agents:
```bash
bash Hooks/sync-agents.sh
```

For module agents (standalone):
```bash
bash Modules/forge-<module>/bin/install-agents.sh
```

### Step 6: Verify

The agent will be available as a `subagent_type` after restarting Claude Code. Verify:
```bash
ls ~/.claude/agents/ | grep "<AgentName>"
```

---

## Validate Workflow

### Step 1: Read the agent file

Read the target agent markdown file.

### Step 2: Check frontmatter

- [ ] `claude.name` present and uses PascalCase
- [ ] `claude.name` has no spaces, hyphens, or abbreviations
- [ ] `claude.name` matches the filename (without .md)
- [ ] `claude.model` is opus, sonnet, or haiku (or absent for default)
- [ ] `claude.description` is present and descriptive
- [ ] `claude.tools` is appropriate for the agent's role (restrict where possible)
- [ ] `title:` matches `claude.name` (vault agents)

### Step 3: Check body structure

- [ ] Starts with blockquote summary (`> ...`)
- [ ] Has Role section (2-3 sentences)
- [ ] Has Expertise section (4-6 items)
- [ ] Has Instructions with actionable numbered steps
- [ ] Has Output Format with structured template
- [ ] Has Constraints with scope boundaries
- [ ] Constraints include honesty clause ("If X is solid, say so")
- [ ] Constraints include team communication clause (for council/team agents)
- [ ] No real PII in examples (use synthetic: Jane Doe, jdoe@example.com, Acme Corp)
- [ ] Total length is 50-80 lines (not too thin, not bloated)
- [ ] No generic filler or redundant content

### Step 4: Check naming uniqueness

```bash
grep -r "claude.name: <name>" Vaults/*/Orchestration/Agents/ Modules/*/agents/ 2>/dev/null | wc -l
```

Should return exactly 1.

### Step 5: Report

**COMPLIANT** or **NON-COMPLIANT** with specific issues and fixes.

---

## Audit Workflow

### Step 1: Scan all agent sources

```bash
bash Hooks/sync-agents.sh --dry-run
```

### Step 2: Check each agent

Run the Validate workflow checklist against every agent with `claude.name`. Report:

| Agent | Name OK | FM OK | Body OK | Issues |
|-------|---------|-------|---------|--------|
| Developer | Y | Y | Y | — |
| ... | ... | ... | ... | ... |

### Step 3: Check for conflicts and deployment

- Duplicate `claude.name` values across source directories
- Names that don't follow PascalCase (must match `^[A-Za-z][A-Za-z0-9]*$`)
- Deployed files without a source (`# synced-from:` comment) — these are user-created
- For module agents: verify defaults.yaml lists all agents in roster (council + standalone)
- For module agents: verify deployed model/tools match defaults.yaml resolution, not just frontmatter

### Step 4: Report summary

Total agents, compliant count, issues found, recommended fixes.

---

## Constraints

- Never create an agent without `claude.name` in frontmatter
- Always use PascalCase for agent names — this is non-negotiable
- Restrict `claude.tools` to minimum needed — don't give write access to read-only agents
- Agent descriptions should be specific enough for routing — vague descriptions cause mis-delegation
- For council/team agents, include "Part of /SkillName, not for standalone use" in `claude.description`
- After creating or modifying agents, always run sync to deploy
