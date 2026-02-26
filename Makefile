# Forge Framework — build, install, and test
#
# Hard dependency: forge-lib (always present).
# All other Rust modules are optional — build/install only if checked out.

FORGE_ROOT := $(CURDIR)
MODULES    := $(FORGE_ROOT)/Modules
CORE       := $(FORGE_ROOT)/Core
BIN_DIR    := $(HOME)/.local/bin

# Module list from defaults.yaml (yq preferred, forge yaml as fallback)
MODULE_LIST := $(shell yq '.modules[]' defaults.yaml 2>/dev/null || yaml list defaults.yaml modules 2>/dev/null)

CLAUDE_SKILLS  := $(FORGE_ROOT)/.claude/skills
CLAUDE_AGENTS  := $(FORGE_ROOT)/.claude/agents
USER_ROOT      := $(shell awk '/^  root:/{gsub(/"/,"",$$2); if($$2!="") {print $$2; exit}}' config.yaml 2>/dev/null || true)
VAULT_SKILLS   := $(if $(USER_ROOT),$(FORGE_ROOT)/$(USER_ROOT)/Orchestration/Skills,)
INSTALL_SKILLS := $(MODULES)/forge-lib/target/release/install-skills
INSTALL_AGENTS := $(MODULES)/forge-lib/target/release/install-agents

# --- Source tracking (Core + forge-lib: always present) ---

CORE_SRC := $(shell find $(CORE)/src -name '*.rs')
LIB_SRC  := $(shell find $(MODULES)/forge-lib/src -name '*.rs' 2>/dev/null)

# --- Optional Rust module discovery ---
# Each block: source tracking + build target accumulation.
# Only evaluated when the module is checked out (Cargo.toml exists).

OPTIONAL_BUILD :=

ifneq ($(wildcard $(MODULES)/forge-tlp/Cargo.toml),)
TLP_SRC := $(shell find $(MODULES)/forge-tlp/src -name '*.rs')
OPTIONAL_BUILD += $(MODULES)/forge-tlp/target/release/safe-read \
                  $(MODULES)/forge-tlp/target/release/safe-write \
                  $(MODULES)/forge-tlp/target/release/blind-metadata \
                  $(MODULES)/forge-tlp/target/release/tlp-guard
endif

ifneq ($(wildcard $(MODULES)/forge-reflect/Cargo.toml),)
REFLECT_SRC := $(shell find $(MODULES)/forge-reflect/src -name '*.rs')
OPTIONAL_BUILD += $(MODULES)/forge-reflect/target/release/reflect \
                  $(MODULES)/forge-reflect/target/release/insight \
                  $(MODULES)/forge-reflect/target/release/surface
endif

ifneq ($(wildcard $(MODULES)/forge-journals/Cargo.toml),)
JOURNALS_SRC := $(shell find $(MODULES)/forge-journals/src -name '*.rs')
OPTIONAL_BUILD += $(MODULES)/forge-journals/target/release/build-templates
endif

ifneq ($(wildcard $(MODULES)/forge-obsidian/Cargo.toml),)
OBSIDIAN_SRC := $(shell find $(MODULES)/forge-obsidian/src -name '*.rs')
OPTIONAL_BUILD += $(MODULES)/forge-obsidian/target/release/obsidian-base
endif

ifneq ($(wildcard $(MODULES)/forge-steering/Cargo.toml),)
STEERING_SRC := $(shell find $(MODULES)/forge-steering/src -name '*.rs')
OPTIONAL_BUILD += $(MODULES)/forge-steering/target/release/dispatch
endif

.PHONY: all build install install-binaries install-hooks install-skills install-agents uninstall test check clean clean-plugins deps templates check-submodules lint security
.PHONY:
.PHONY: validate prune

# --- Submodule check ---
# Only forge-lib is required. All other modules are optional.

define check_submodules
	@if [ ! -f "$(MODULES)/forge-lib/Cargo.toml" ]; then \
	  echo ""; \
	  echo "ERROR: Git submodules are not initialized."; \
	  echo "Run: git submodule update --init --recursive"; \
	  echo ""; \
	  exit 1; \
	fi
endef

all: build

# --- Build (with source-level dependency tracking) ---

# Core (always present)
$(CORE)/target/release/yaml: $(CORE)/Cargo.toml $(CORE_SRC)
	cargo build --release --manifest-path $(CORE)/Cargo.toml

# forge-lib (always present)
$(MODULES)/forge-lib/target/release/strip-front \
$(MODULES)/forge-lib/target/release/install-agents \
$(MODULES)/forge-lib/target/release/install-skills \
$(MODULES)/forge-lib/target/release/validate-module: $(MODULES)/forge-lib/Cargo.toml $(LIB_SRC)
	$(MAKE) -C $(MODULES)/forge-lib build

# Optional Rust modules (build rules only defined when module is present)

ifneq ($(wildcard $(MODULES)/forge-tlp/Cargo.toml),)
$(MODULES)/forge-tlp/target/release/safe-read \
$(MODULES)/forge-tlp/target/release/safe-write \
$(MODULES)/forge-tlp/target/release/blind-metadata \
$(MODULES)/forge-tlp/target/release/tlp-guard: $(MODULES)/forge-tlp/Cargo.toml $(TLP_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-tlp/Cargo.toml
endif

ifneq ($(wildcard $(MODULES)/forge-reflect/Cargo.toml),)
$(MODULES)/forge-reflect/target/release/reflect \
$(MODULES)/forge-reflect/target/release/insight \
$(MODULES)/forge-reflect/target/release/surface: $(MODULES)/forge-reflect/Cargo.toml $(REFLECT_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-reflect/Cargo.toml
endif

ifneq ($(wildcard $(MODULES)/forge-journals/Cargo.toml),)
$(MODULES)/forge-journals/target/release/build-templates: $(MODULES)/forge-journals/Cargo.toml $(JOURNALS_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-journals/Cargo.toml
endif

ifneq ($(wildcard $(MODULES)/forge-obsidian/Cargo.toml),)
$(MODULES)/forge-obsidian/target/release/obsidian-base: $(MODULES)/forge-obsidian/Cargo.toml $(OBSIDIAN_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-obsidian/Cargo.toml
endif

ifneq ($(wildcard $(MODULES)/forge-steering/Cargo.toml),)
$(MODULES)/forge-steering/target/release/dispatch: $(MODULES)/forge-steering/Cargo.toml $(STEERING_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-steering/Cargo.toml
endif

build: check-submodules \
       $(CORE)/target/release/yaml \
       $(MODULES)/forge-lib/target/release/strip-front \
       $(MODULES)/forge-lib/target/release/install-agents \
       $(MODULES)/forge-lib/target/release/install-skills \
       $(MODULES)/forge-lib/target/release/validate-module \
       $(OPTIONAL_BUILD)

check-submodules:
	$(check_submodules)

# --- Templates (post-build, delegated to modules) ---

templates:
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/Makefile" ] && grep -q '^templates:' "$(MODULES)/$$m/Makefile" 2>/dev/null; then \
	    echo "--- $$m ---"; \
	    $(MAKE) -C "$(MODULES)/$$m" FORGE_LIB=$(MODULES)/forge-lib FORGE_ROOT=$(FORGE_ROOT) templates || exit 1; \
	  fi; \
	done

# --- Install ---

install: build install-binaries install-hooks install-skills install-agents templates
	@echo "Installation complete. Restart your session."

install-binaries:
	@mkdir -p $(BIN_DIR)
	@ln -sf $(CORE)/target/release/yaml               $(BIN_DIR)/yaml
	@if [ -f "$(MODULES)/forge-steering/target/release/dispatch" ]; then \
	  ln -sf $(MODULES)/forge-steering/target/release/dispatch $(BIN_DIR)/dispatch; \
	fi
	@ln -sf $(MODULES)/forge-lib/target/release/strip-front        $(BIN_DIR)/strip-front
	@ln -sf $(MODULES)/forge-lib/target/release/install-agents     $(BIN_DIR)/install-agents
	@ln -sf $(MODULES)/forge-lib/target/release/install-skills     $(BIN_DIR)/install-skills
	@ln -sf $(MODULES)/forge-lib/target/release/validate-module    $(BIN_DIR)/validate-module
	@for pair in \
	  "forge-tlp:safe-read" "forge-tlp:safe-write" "forge-tlp:blind-metadata" "forge-tlp:tlp-guard" \
	  "forge-reflect:insight" "forge-reflect:reflect" "forge-reflect:surface" \
	  "forge-journals:build-templates" \
	  "forge-obsidian:obsidian-base"; do \
	  mod=$${pair%%:*}; bin=$${pair#*:}; \
	  src="$(MODULES)/$$mod/target/release/$$bin"; \
	  if [ -f "$$src" ]; then ln -sf "$$src" "$(BIN_DIR)/$$bin"; fi; \
	done
	@echo "  binaries symlinked to $(BIN_DIR)"

install-hooks:
	@mkdir -p .claude
	@python3 -c '\
	import json, os; \
	sf = ".claude/settings.json"; \
	s = json.load(open(sf)) if os.path.exists(sf) else {}; \
	events = { \
	    "SessionStart": [ \
	        {"hooks": [{"type": "command", "command": "dispatch SessionStart"}]} \
	    ], \
	    "PreToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "dispatch PreToolUse"}]}], \
	    "PostToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "dispatch PostToolUse"}]}], \
	    "Stop": [{"hooks": [{"type": "command", "command": "dispatch Stop"}]}], \
	    "PreCompact": [{"hooks": [{"type": "command", "command": "dispatch PreCompact"}]}], \
	    "UserPromptSubmit": [{"hooks": [{"type": "command", "command": "dispatch UserPromptSubmit"}]}], \
	    "SubagentStop": [{"hooks": [{"type": "command", "command": "dispatch SubagentStop"}]}], \
	    "SessionEnd": [{"hooks": [{"type": "command", "command": "dispatch SessionEnd"}]}], \
	    "Notification": [{"hooks": [{"type": "command", "command": "dispatch Notification"}]}] \
	}; \
	s["hooks"] = events; \
	f = open(sf, "w"); json.dump(s, f, indent=2); f.write("\n"); f.close()'
	@echo "  hooks installed to .claude/settings.json"

install-skills:
	@mkdir -p $(CLAUDE_SKILLS)
	@for m in $(if $(PATH_FILTER),$(PATH_FILTER),$(CORE) $(MODULES)/*); do \
	  if [ -d "$$m/skills" ]; then \
	    "$(INSTALL_SKILLS)" "$$m/skills" --provider claude --dst "$(CLAUDE_SKILLS)"; \
	  fi; \
	done
	@if [ -z "$(PATH_FILTER)" ] && [ -n "$(VAULT_SKILLS)" ] && [ -d "$(VAULT_SKILLS)" ]; then \
	  "$(INSTALL_SKILLS)" "$(VAULT_SKILLS)" --provider claude --dst "$(CLAUDE_SKILLS)"; \
	fi
	@count=$$(ls -d $(CLAUDE_SKILLS)/*/ 2>/dev/null | wc -l | tr -d ' '); \
	echo "  $$count skills installed to $(CLAUDE_SKILLS)"

install-agents:
	@if [ -d "$(MODULES)/forge-council/agents" ]; then \
	  "$(INSTALL_AGENTS)" "$(MODULES)/forge-council/agents" --scope all; \
	else \
	  echo "  agents: skipped (forge-council not available)"; \
	fi

clean-plugins:
	@command rm -rf "$(CLAUDE_SKILLS)" "$(CLAUDE_AGENTS)"
	@echo "  cleaned $(CLAUDE_SKILLS) and $(CLAUDE_AGENTS)"

# --- Uninstall ---

uninstall:
	@for b in yaml dispatch safe-read safe-write blind-metadata tlp-guard reflect insight surface obsidian-base strip-front install-agents install-skills validate-module; do \
	  if [ -L "$(BIN_DIR)/$$b" ]; then command rm -f "$(BIN_DIR)/$$b"; echo "  removed $$b"; fi; \
	done
	@echo "Uninstalled from $(BIN_DIR)"

# --- Test ---

test:
	cargo test --manifest-path $(CORE)/Cargo.toml
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/Makefile" ] && grep -q '^test:' "$(MODULES)/$$m/Makefile" 2>/dev/null; then \
	    echo "--- $$m ---"; \
	    $(MAKE) -C "$(MODULES)/$$m" FORGE_LIB=$(MODULES)/forge-lib test || exit 1; \
	  fi; \
	done
	@echo "=== Shell Tests ==="
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/tests/test.sh" ]; then \
	    echo "--- $$m ---"; \
	    bash "$(MODULES)/$$m/tests/test.sh" || exit 1; \
	  fi; \
	done

# --- Check (dry-run audit) ---

check:
	@echo "=== Prerequisites ==="
	@command -v cargo >/dev/null && echo "  ok cargo" || echo "  MISSING cargo"
	@command -v python3 >/dev/null && echo "  ok python3" || echo "  MISSING python3"
	@command -v git >/dev/null && echo "  ok git" || echo "  MISSING git"
	@command -v gh >/dev/null && echo "  ok gh" || echo "  MISSING gh (brew install gh)"
	@echo "=== Security Tools ==="
	@command -v mdschema >/dev/null && echo "  ok mdschema" || echo "  MISSING mdschema (brew install jackchuka/tap/mdschema)"
	@command -v shellcheck >/dev/null && echo "  ok shellcheck" || echo "  MISSING shellcheck (brew install shellcheck)"
	@command -v semgrep >/dev/null && echo "  ok semgrep" || echo "  MISSING semgrep (brew install semgrep)"
	@command -v trufflehog >/dev/null && echo "  ok trufflehog" || echo "  MISSING trufflehog (brew install trufflehog)"
	@command -v bandit >/dev/null && echo "  ok bandit" || echo "  MISSING bandit (pipx install bandit)"
	@echo "=== Binaries ==="
	@for b in yaml dispatch safe-read safe-write blind-metadata tlp-guard reflect insight surface obsidian-base strip-front install-agents install-skills validate-module; do \
	  command -v $$b >/dev/null && echo "  ok $$b" || echo "  MISSING $$b (run make install)"; \
	done
	@echo "=== Modules ==="
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/module.yaml" ]; then echo "  ok $$m"; else echo "  MISSING $$m"; fi; \
	done
	@echo "=== Skill Discovery ==="
	@if [ -d $(CLAUDE_SKILLS) ]; then \
	  count=$$(ls -d $(CLAUDE_SKILLS)/*/ 2>/dev/null | wc -l | tr -d ' '); \
	  echo "  ok $$count skills in .claude/skills/"; \
	else \
	  echo "  FAIL: no skills installed (run make install)"; \
	fi
	@echo "=== Platform Modules ==="
	@for m in forge-apple forge-microsoft forge-google forge-proton; do \
	  if test -f $(MODULES)/$$m/module.yaml; then \
	    if ls $(MODULES)/$$m/skills/*/SKILL.md >/dev/null 2>&1; then \
	      echo "  ok $$m"; \
	    else \
	      echo "  scaffold $$m"; \
	    fi; \
	  fi; \
	done

# --- Validate (ecosystem integrity) ---

validate:
	@echo "=== Module Versions ==="
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/module.yaml" ]; then \
	    v=$$(awk '/^version:/{print $$2; exit}' "$(MODULES)/$$m/module.yaml"); \
	    echo "  ok $$m: $$v"; \
	  fi; \
	done
	@echo "=== Installed Skills ==="
	@if [ -d $(CLAUDE_SKILLS) ]; then \
	  count=$$(ls -d $(CLAUDE_SKILLS)/*/ 2>/dev/null | wc -l | tr -d ' '); \
	  missing=0; \
	  for sd in $(CLAUDE_SKILLS)/*/; do \
	    s=$$(basename "$$sd"); \
	    if [ ! -f "$$sd/SKILL.yaml" ]; then \
	      echo "  MISSING SKILL.yaml: $$s"; \
	      missing=$$((missing + 1)); \
	    fi; \
	  done; \
	  echo "  $$count skills installed ($$missing missing SKILL.yaml)"; \
	else \
	  echo "  FAIL: no skills installed (run make install)"; \
	fi
	@echo "=== Hooks ==="
	@if [ -f .claude/settings.json ]; then \
	  hook_count=$$(python3 -c "import json; h=json.load(open('.claude/settings.json')).get('hooks',{}); print(len(h))" 2>/dev/null || echo 0); \
	  echo "  $$hook_count hook events configured"; \
	else \
	  echo "  FAIL: no .claude/settings.json (run make install)"; \
	fi
	@echo "=== Lib Consistency ==="
	@echo "  ok (Core/lib removed — canonical source is Modules/forge-lib)"
	@echo "=== Permission Sanity ==="
	@if [ -f .claude/settings.local.json ]; then \
	  python3 -c "\
	import json; \
	data = json.load(open('.claude/settings.local.json')); \
	entries = data.get('permissions', {}).get('allow', []); \
	total = len(entries); \
	bash_e = [e for e in entries if e.startswith('Bash(')]; \
	web_e = [e for e in entries if e.startswith('WebFetch(')]; \
	print(f'  {total} entries (Bash: {len(bash_e)}, WebFetch: {len(web_e)}, other: {total - len(bash_e) - len(web_e)})'); \
	dangerous = [e for e in entries if e in ['Bash(bash:*)', 'Bash(env:*)']]; \
	[print(f'  DANGEROUS: {e}') for e in dangerous]; \
	warn = [e for e in entries if e in ['Bash(source:*)', 'Bash(find:*)', 'Bash(osascript:*)']]; \
	[print(f'  WARN: {e} (broad wildcard)') for e in warn]; \
	print('  WARNING: >100 entries, consider pruning') if total > 100 else None"; \
	fi

# --- Prune (cross-ecosystem cleanup) ---

prune:
	@echo "=== Removing cross-ecosystem platform directories ==="
	@for d in .gemini .codex .opencode; do \
	  if [ -d "$$d" ]; then \
	    echo "  removing $$d/"; \
	    command rm -rf "$$d"; \
	    echo "  removed $$d/"; \
	  fi; \
	done
	@echo "Pruned. Run 'bash Core/bin/forge-update.sh --platform all' to regenerate."

# --- Dependencies ---

deps:
	@command -v cargo >/dev/null || curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
	@command -v gh >/dev/null || { echo "  MISSING gh — install from https://cli.github.com/"; exit 1; }
	@if [ "$$(uname)" = "Darwin" ] && [ -f "$(MODULES)/forge-apple/module.yaml" ]; then \
	  if ! command -v brew >/dev/null; then \
	    echo ""; \
	    echo "  macOS detected with forge-apple submodule."; \
	    echo "  Homebrew recommended: https://brew.sh/"; \
	    echo "  See Modules/forge-apple/INSTALL.md for macOS dependencies."; \
	    echo ""; \
	  else \
	    echo "  ok brew (macOS deps available — see Modules/forge-apple/INSTALL.md)"; \
	  fi; \
	fi
	@echo "=== Security Tools ==="
	@if command -v brew >/dev/null; then \
	  command -v mdschema >/dev/null || { echo "  installing mdschema..."; brew install jackchuka/tap/mdschema; }; \
	  command -v shellcheck >/dev/null || { echo "  installing shellcheck..."; brew install shellcheck; }; \
	  command -v semgrep >/dev/null || { echo "  installing semgrep..."; brew install semgrep; }; \
	  command -v trufflehog >/dev/null || { echo "  installing trufflehog..."; brew install trufflehog; }; \
	  echo "  ok brew security tools"; \
	else \
	  echo "  SKIP security tools (brew not available)"; \
	fi
	@command -v pipx >/dev/null && { command -v bandit >/dev/null || { echo "  installing bandit..."; pipx install bandit; }; } || \
	  echo "  SKIP bandit (pipx not available — pip install pipx)"

# --- Lint ---

lint:
	@echo "=== Core (fmt + clippy) ==="
	cargo fmt --manifest-path $(CORE)/Cargo.toml --check
	cargo clippy --manifest-path $(CORE)/Cargo.toml -- -D warnings
	@echo "=== Modules ==="
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/Makefile" ] && grep -q '^lint:' "$(MODULES)/$$m/Makefile" 2>/dev/null; then \
	    echo "--- $$m ---"; \
	    $(MAKE) -C "$(MODULES)/$$m" FORGE_LIB=$(MODULES)/forge-lib lint || exit 1; \
	  fi; \
	done
	@echo "=== Shell (shellcheck) ==="
	@if command -v shellcheck >/dev/null; then \
	  find $(CORE) $(MODULES) -name '*.sh' -not -path '*/target/*' | xargs shellcheck -S warning 2>/dev/null || true; \
	else \
	  echo "  SKIP shellcheck (not installed)"; \
	fi
	@echo "=== Markdown Schema (mdschema) ==="
	@if command -v mdschema >/dev/null 2>&1; then \
	  if [ -f .mdschema ]; then \
	    echo "  root (.mdschema)"; \
	    mdschema check "*.md" --schema .mdschema; \
	  fi; \
	fi
	@for m in $(MODULE_LIST); do \
	  if grep -q 'lint-schema' "$(MODULES)/$$m/Makefile" 2>/dev/null; then \
	    echo "  $$m"; \
	    $(MAKE) -C "$(MODULES)/$$m" FORGE_LIB=$(MODULES)/forge-lib lint-schema; \
	  fi; \
	done
	@echo "=== Semgrep (OWASP) ==="
	@if command -v semgrep >/dev/null; then \
	  semgrep scan --config=p/owasp-top-ten --metrics=off --quiet . || true; \
	else \
	  echo "  SKIP semgrep (not installed)"; \
	fi

# --- Security scan ---

security:
	@echo "=== OWASP Scan (semgrep) ==="
	@semgrep scan --config=p/owasp-top-ten --metrics=off .
	@echo "=== Secret Validation (trufflehog) ==="
	@trufflehog git file://. --since-commit HEAD --results=verified,unknown --fail

# --- Clean ---

clean:
	cargo clean --manifest-path $(CORE)/Cargo.toml 2>/dev/null || true
	@for m in $(MODULE_LIST); do \
	  if [ -f "$(MODULES)/$$m/Makefile" ] && grep -q '^clean:' "$(MODULES)/$$m/Makefile" 2>/dev/null; then \
	    $(MAKE) -C "$(MODULES)/$$m" FORGE_LIB=$(MODULES)/forge-lib clean; \
	  fi; \
	done
