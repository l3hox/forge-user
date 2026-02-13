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

.PHONY: all build install test check clean deps templates

all: build

# --- Build (with source-level dependency tracking) ---

$(CORE)/target/release/yaml $(CORE)/target/release/dispatch: $(CORE)/Cargo.toml $(CORE_SRC)
	cargo build --release --manifest-path $(CORE)/Cargo.toml

$(MODULES)/forge-tlp/target/release/safe-read: $(MODULES)/forge-tlp/Cargo.toml $(TLP_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-tlp/Cargo.toml

$(MODULES)/forge-reflect/target/release/reflect: $(MODULES)/forge-reflect/Cargo.toml $(REFLECT_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-reflect/Cargo.toml

$(MODULES)/forge-journals/target/release/build-templates: $(MODULES)/forge-journals/Cargo.toml $(JOURNALS_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-journals/Cargo.toml

$(MODULES)/forge-obsidian/target/release/obsidian-base: $(MODULES)/forge-obsidian/Cargo.toml $(OBSIDIAN_SRC)
	cargo build --release --manifest-path $(MODULES)/forge-obsidian/Cargo.toml

build: $(CORE)/target/release/yaml \
       $(CORE)/target/release/dispatch \
       $(MODULES)/forge-tlp/target/release/safe-read \
       $(MODULES)/forge-reflect/target/release/reflect \
       $(MODULES)/forge-journals/target/release/build-templates \
       $(MODULES)/forge-obsidian/target/release/obsidian-base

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
	@ln -sf $(MODULES)/forge-tlp/target/release/blind-metadata  $(BIN_DIR)/blind-metadata
	@ln -sf $(MODULES)/forge-tlp/target/release/tlp-guard       $(BIN_DIR)/tlp-guard
	@ln -sf $(MODULES)/forge-reflect/target/release/insight     $(BIN_DIR)/insight
	@ln -sf $(MODULES)/forge-reflect/target/release/reflect     $(BIN_DIR)/reflect
	@ln -sf $(MODULES)/forge-reflect/target/release/surface     $(BIN_DIR)/surface
	@ln -sf $(MODULES)/forge-journals/target/release/build-templates $(BIN_DIR)/build-templates
	@ln -sf $(MODULES)/forge-obsidian/target/release/obsidian-base  $(BIN_DIR)/obsidian-base
	@echo "Installed to $(BIN_DIR)"

# --- Test ---

test:
	cargo test --manifest-path $(CORE)/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-tlp/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-journals/Cargo.toml
	cargo test --manifest-path $(MODULES)/forge-reflect/Cargo.toml

# --- Check (dry-run audit) ---

check:
	@echo "=== Prerequisites ==="
	@command -v cargo >/dev/null && echo "  ok cargo" || echo "  MISSING cargo"
	@command -v python3 >/dev/null && echo "  ok python3" || echo "  MISSING python3"
	@command -v git >/dev/null && echo "  ok git" || echo "  MISSING git"
	@command -v yt-dlp >/dev/null && echo "  ok yt-dlp" || echo "  -- yt-dlp (optional)"
	@command -v gh >/dev/null && echo "  ok gh" || echo "  -- gh (optional)"
	@command -v ekctl >/dev/null && echo "  ok ekctl" || echo "  -- ekctl (optional)"
	@echo "=== Binaries ==="
	@for b in yaml dispatch safe-read blind-metadata tlp-guard reflect insight surface build-templates obsidian-base; do \
	  command -v $$b >/dev/null && echo "  ok $$b" || echo "  MISSING $$b (run make install)"; \
	done
	@echo "=== Modules ==="
	@for m in forge-obsidian forge-steering forge-avatar forge-tlp forge-journals forge-reflect; do \
	  test -f $(MODULES)/$$m/module.yaml && echo "  ok $$m" || echo "  MISSING $$m"; \
	done

# --- Dependencies ---

deps:
	@command -v brew >/dev/null || /bin/bash -c "$$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
	@command -v cargo >/dev/null || curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y
	brew install yt-dlp gh 2>/dev/null || true

# --- Clean ---

clean:
	@for c in $(CORE) $(MODULES)/forge-tlp $(MODULES)/forge-reflect $(MODULES)/forge-journals $(MODULES)/forge-obsidian; do \
	  cargo clean --manifest-path $$c/Cargo.toml 2>/dev/null || true; \
	done
