# Security Scanning

Forge's security posture: what's built-in, what to install, and what's on the roadmap.

## Current Coverage

| Concern | Tool | Layer | Integration |
|---------|------|-------|-------------|
| Destructive commands | [claude-code-safety-net](https://github.com/kenryu42/claude-code-safety-net) | PreToolUse (external plugin) | `Core/src/audit.rs` surfaces blocked commands at SessionStart |
| Secret redaction (runtime) | safe-read | forge-tlp (native) | Gitleaks regex patterns in `redact/mod.rs` — strips secrets from AMBER files |
| Secret scanning (commit-time) | gitleaks | Pre-commit hook | `/SecretScan` skill documents setup |
| File access control | tlp-guard | forge-tlp (native) | `.tlp` config files, PreToolUse gate |
| Shell linting | shellcheck | Pre-commit / `make lint` | All modules ship shell scripts |

## Recommended Tools

Install all with `make deps` from the forge root, or individually:

### safety-net — Destructive Command Protection

Blocks `rm -rf`, `git reset --hard`, force pushes, and similar destructive operations before they execute. Uses semantic analysis to catch flag reordering and shell wrappers.

```bash
# Claude Code
/plugin marketplace add kenryu42/cc-marketplace
/plugin install safety-net@cc-marketplace

# Verify
npx cc-safety-net doctor
npx cc-safety-net explain "git reset --hard"
```

Forge surfaces blocked commands automatically via `Core/src/audit.rs` at SessionStart.

### semgrep — OWASP Static Analysis

Lightweight SAST covering OWASP Top 10 across 30+ languages. Rust support is GA; shell is experimental but functional.

```bash
brew install semgrep

# Scan with OWASP rules
semgrep scan --config=p/owasp-top-ten --metrics=off .

# Or via make
make lint       # includes semgrep
make security   # dedicated security scan
```

### trufflehog — Live Secret Validation

Detects 700+ credential types and validates whether found secrets are still active by testing them against live APIs. Complements gitleaks (which is fast but can't validate).

```bash
brew install trufflehog

# Scan recent commits for verified secrets
trufflehog git file://. --since-commit HEAD --results=verified,unknown --fail

# Or via make
make security
```

Best for CI/CD or manual scans — too slow for pre-commit hooks on large repos.

### bandit — Python Security Linting

AST-based security linter for Python. Finds hardcoded credentials, insecure deserialization, SQL injection, weak crypto.

```bash
pipx install bandit

# Scan a directory
bandit -r /path/to/python/code -ll    # high severity only
```

### shellcheck — Shell Script Linting

Static analysis for shell scripts. Catches quoting issues, undefined variables, and unsafe patterns.

```bash
brew install shellcheck

# Lint all forge scripts
make lint
```

## Per-Language Guide

| Language | Tools | Modules |
|----------|-------|---------|
| Rust | semgrep (OWASP), clippy (pedantic), fmt | forge-tlp, forge-reflect, forge-journals, forge-obsidian, Core |
| Shell | shellcheck, semgrep (experimental) | All modules |
| Python | bandit, semgrep | Scripts in Scratch/, Hooks/ |

## Future: PII Detection

No mature open-source tool exists for PII detection in code/configs. This is a natural extension of forge-tlp's redaction pipeline — the same `OnceLock` + compiled regex pattern used for `SECRET_PATTERNS` can support `PII_PATTERNS`.

Proposed pipeline extension:
```
safe-read stages:
  1. TLP redaction (existing) — strips #tlp/red blocks
  2. Secret redaction (existing) — gitleaks patterns → [SECRET REDACTED]
  3. PII redaction (future) — email, phone, CC, national IDs → [PII REDACTED]
```

Opt-in via `.tlp` config:
```yaml
pii:
  enabled: true
  patterns: [email, phone, credit_card, ssn]
```

## Skipped Tools

| Tool | Reason |
|------|--------|
| eslint-plugin-security | High false positives (80% miss rate), only 14 rules, low maintenance |
| CodeQL / SonarQube | Enterprise-weight CI/CD tools, not CLI-friendly |
| Amazon Macie / Strac | Cloud/database PII tools, not designed for source code |
| detect-secrets (Yelp) | Secrets only (no PII), baseline-file approach adds complexity without clear benefit over gitleaks |
