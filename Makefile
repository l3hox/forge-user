# Forge Framework — build, install, and test

FORGE_ROOT := $(CURDIR)
MODULES    := $(FORGE_ROOT)/Modules
CORE       := $(FORGE_ROOT)/Core
BIN_DIR    := $(HOME)/.local/bin

CORE_SRC      := $(shell find $(CORE)/src -name '*.rs')
TLP_SRC       := $(shell find $(MODULES)/forge-tlp/src -name '*.rs')
REFLECT_SRC   := $(shell find $(MODULES)/forge-reflect/src -name '*.rs')
JOURNALS_SRC  := $(shell find $(MODULES)/forge-journals/src -name '*.rs')
OBSIDIAN_SRC  := $(shell find $(MODULES)/forge-obsidian/src -name '*.rs')

.PHONY: all build install uninstall test check clean deps templates check-submodules lint security

# --- Submodule check ---
# Detect empty module directories from a non-recursive git clone.

define check_submodules
	@if [ ! -f "$(MODULES)/forge-tlp/Cargo.toml" ]; then \
	  echo ""; \
	  echo "ERROR: Git submodules are not initialized."; \
	  echo "Run: git submodule update --init --recursive"; \
	  echo ""; \
	  exit 1; \
	fi
endef

all: build

# --- Build (with source-level dependency tracking) ---

$(CORE)/target/release/yaml $(CORE)/target/release/dispatch: $(CORE)/Cargo.toml $(CORE_SRC)
	cargo build --release --manifest-path $(CORE)/Cargo.toml

$(MODULES)/forge-tlp/target/release/safe-read \
$(MODULES)/forge-tlp/target/release/safe-write \
$(MODULES)/forge-tlp/target/release/blind-metadata \
$(MODULES)/forge-tlp/target/release/tlp-guard: $(MODULES)/forge-tlp/Cargo.toml $(TLP_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-tlp/Cargo.toml

$(MODULES)/forge-reflect/target/release/reflect \
$(MODULES)/forge-reflect/target/release/insight \
$(MODULES)/forge-reflect/target/release/surface: $(MODULES)/forge-reflect/Cargo.toml $(REFLECT_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-reflect/Cargo.toml

$(MODULES)/forge-journals/target/release/build-templates: $(MODULES)/forge-journals/Cargo.toml $(JOURNALS_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-journals/Cargo.toml

$(MODULES)/forge-obsidian/target/release/obsidian-base: $(MODULES)/forge-obsidian/Cargo.toml $(OBSIDIAN_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-obsidian/Cargo.toml

build: check-submodules $(CORE)/target/release/yaml \
       $(CORE)/target/release/dispatch \
       $(MODULES)/forge-tlp/target/release/safe-read \
       $(MODULES)/forge-tlp/target/release/safe-write \
       $(MODULES)/forge-tlp/target/release/blind-metadata \
       $(MODULES)/forge-tlp/target/release/tlp-guard \
       $(MODULES)/forge-reflect/target/release/reflect \
       $(MODULES)/forge-reflect/target/release/insight \
       $(MODULES)/forge-reflect/target/release/surface \
       $(MODULES)/forge-journals/target/release/build-templates \
       $(MODULES)/forge-obsidian/target/release/obsidian-base

check-submodules:
	$(check_submodules)

# --- Templates (post-build) ---

templates: $(MODULES)/forge-journals/target/release/build-templates $(MODULES)/forge-tlp/target/release/safe-read
	CLAUDE_PLUGIN_ROOT="$(MODULES)/forge-journals" \
	CLAUDE_PROJECT_ROOT="$(FORGE_ROOT)" \
	  $< --safe-read $(MODULES)/forge-tlp/target/release/safe-read

# --- Install ---

install: build templates
	@mkdir -p $(BIN_DIR)
	@ln -sf $(CORE)/target/release/yaml               $(BIN_DIR)/yaml
	@ln -sf $(CORE)/target/release/dispatch            $(BIN_DIR)/dispatch
	@ln -sf $(MODULES)/forge-tlp/target/release/safe-read       $(BIN_DIR)/safe-read
	@ln -sf $(MODULES)/forge-tlp/target/release/safe-write      $(BIN_DIR)/safe-write
	@ln -sf $(MODULES)/forge-tlp/target/release/blind-metadata  $(BIN_DIR)/blind-metadata
	@ln -sf $(MODULES)/forge-tlp/target/release/tlp-guard       $(BIN_DIR)/tlp-guard
	@ln -sf $(MODULES)/forge-reflect/target/release/insight     $(BIN_DIR)/insight
	@ln -sf $(MODULES)/forge-reflect/target/release/reflect     $(BIN_DIR)/reflect
	@ln -sf $(MODULES)/forge-reflect/target/release/surface     $(BIN_DIR)/surface
	@ln -sf $(MODULES)/forge-journals/target/release/build-templates $(BIN_DIR)/build-templates
	@ln -sf $(MODULES)/forge-obsidian/target/release/obsidian-base  $(BIN_DIR)/obsidian-base
	@echo "Installed to $(BIN_DIR)"

# --- Uninstall ---

uninstall:
	@for b in yaml dispatch safe-read safe-write blind-metadata tlp-guard reflect insight surface build-templates obsidian-base; do \
	  if [ -L "$(BIN_DIR)/$$b" ]; then command rm -f "$(BIN_DIR)/$$b"; echo "  removed $$b"; fi; \
	done
	@echo "Uninstalled from $(BIN_DIR)"

# --- Test ---

test:
	cargo test --manifest-path $(CORE)/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-tlp/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-journals/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-reflect/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-obsidian/Cargo.toml

# --- Check (dry-run audit) ---

check:
	@echo "=== Prerequisites ==="
	@command -v cargo >/dev/null && echo "  ok cargo" || echo "  MISSING cargo"
	@command -v python3 >/dev/null && echo "  ok python3" || echo "  MISSING python3"
	@command -v git >/dev/null && echo "  ok git" || echo "  MISSING git"
	@command -v gh >/dev/null && echo "  ok gh" || echo "  MISSING gh (brew install gh)"
	@echo "=== Security Tools ==="
	@command -v shellcheck >/dev/null && echo "  ok shellcheck" || echo "  MISSING shellcheck (brew install shellcheck)"
	@command -v semgrep >/dev/null && echo "  ok semgrep" || echo "  MISSING semgrep (brew install semgrep)"
	@command -v trufflehog >/dev/null && echo "  ok trufflehog" || echo "  MISSING trufflehog (brew install trufflehog)"
	@command -v bandit >/dev/null && echo "  ok bandit" || echo "  MISSING bandit (pipx install bandit)"
	@echo "=== Binaries ==="
	@for b in yaml dispatch safe-read safe-write blind-metadata tlp-guard reflect insight surface build-templates obsidian-base; do \
	  command -v $$b >/dev/null && echo "  ok $$b" || echo "  MISSING $$b (run make install)"; \
	done
	@echo "=== Modules ==="
	@for m in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do \
	  test -f $(MODULES)/$$m/module.yaml && echo "  ok $$m" || echo "  MISSING $$m"; \
	done
	@echo "=== Skill Discovery ==="
	@skills_line="$$(bash $(CORE)/bin/list-skills.sh 2>/dev/null | tail -1 || true)"; \
	if echo "$$skills_line" | grep -Eq '^[0-9]+ skills discovered$$'; then \
	  count="$$(echo "$$skills_line" | awk '{print $$1}')"; \
	  if [ "$$count" -gt 0 ]; then \
	    echo "  ok $$skills_line"; \
	  else \
	    echo "  FAIL no skills discovered (run: bash Core/bin/forge-update.sh --platform all)"; \
	  fi; \
	else \
	  echo "  FAIL list-skills unavailable (run: bash Core/bin/forge-update.sh --platform all)"; \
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
	@echo "=== Rust (fmt + clippy) ==="
	@for c in $(CORE)/Cargo.toml $(MODULES)/forge-tlp/Cargo.toml $(MODULES)/forge-reflect/Cargo.toml $(MODULES)/forge-journals/Cargo.toml $(MODULES)/forge-obsidian/Cargo.toml; do \
	  echo "  $$c"; \
	  cargo fmt --manifest-path $$c --check && \
	  cargo clippy --manifest-path $$c -- -D warnings; \
	done
	@echo "=== Shell (shellcheck) ==="
	@if command -v shellcheck >/dev/null; then \
	  find $(CORE) $(MODULES) -name '*.sh' -not -path '*/target/*' | xargs shellcheck -S warning 2>/dev/null || true; \
	else \
	  echo "  SKIP shellcheck (not installed)"; \
	fi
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
	@for c in $(CORE) $(MODULES)/forge-tlp $(MODULES)/forge-reflect $(MODULES)/forge-journals $(MODULES)/forge-obsidian; do \
	  cargo clean --manifest-path $$c/Cargo.toml 2>/dev/null || true; \
	done
