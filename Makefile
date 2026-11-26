# ============================================================
# ASTRA - Snakemake Variant Analysis Pipeline
# Makefile
# ============================================================

SHELL=/bin/bash

ENV_NAME=astra
ENV_FILE=environment.yaml
ENV_METADATA=.astra_envpath
SCRIPT_PATH=run.astra.sh

# User can override install path: make install prefix=/path/to/env
prefix ?=
p ?=
export prefix p

.PHONY: help check install update clean run dry-run rocrate rocrate-full

# ------------------------------------------------------------
# Help
# ------------------------------------------------------------
help:
	@echo ""
	@echo "Usage:"
	@echo "  make install [prefix=/path]   Create Conda environment"
	@echo "  make update [prefix=/path]    Recreate environment"
	@echo "  make clean                    Remove environment"
	@echo "  make run                      Execute the ASTRA pipeline"
	@echo "  make dry-run                  Simulate workflow execution"
	@echo "  make rocrate                  Generate RO-Crate metadata only"
	@echo "  make rocrate-full             Generate complete RO-Crate"
	@echo ""
	@echo "Run parameters:"
	@echo '    p="params"   Extra Snakemake parameters'
	@echo ""
	@echo "Examples:"
	@echo "    make install"
	@echo "    make install prefix=/opt/envs/astra"
	@echo '    make run p="--cores 16"'
	@echo '    make run p="--profile profiles/drmaa"'
	@echo "    make rocrate"
	@echo ""

# ------------------------------------------------------------
# Check for Conda installation
# ------------------------------------------------------------
check:
	@echo "Checking for Conda..."
	@command -v conda >/dev/null 2>&1 || { \
		echo "ERROR: Conda not found. Install Miniconda or Anaconda."; \
		exit 1; \
	}
	@echo "Conda detected."

# ------------------------------------------------------------
# Install environment (with optional --prefix)
# ------------------------------------------------------------
install: check
	@set -e; \
	ENV_PREFIX=$${prefix:-$$HOME/.conda/envs/$(ENV_NAME)}; \
	ENV_PREFIX=$$(realpath -m -- "$$ENV_PREFIX"); \
	echo "Installing environment '$(ENV_NAME)' at $$ENV_PREFIX"; \
	if [ -d "$$ENV_PREFIX" ]; then \
		[ -d "$$ENV_PREFIX/conda-meta" ] || { echo "ERROR: Not a Conda environment: $$ENV_PREFIX"; exit 1; }; \
		read -r -p "Overwrite existing environment? [y/N] " ans; \
		if [[ ! "$$ans" =~ ^[yY] ]]; then \
			echo "Skipping installation."; exit 0; \
		fi; \
		conda remove --prefix "$$ENV_PREFIX" --all -y; \
	fi; \
	conda env create --prefix "$$ENV_PREFIX" --file "$(ENV_FILE)"; \
	chmod +x "$(SCRIPT_PATH)"; \
	printf '%s\n' "$$ENV_PREFIX" > "$(ENV_METADATA)"; \
	echo "Installation complete. Environment path saved to $(ENV_METADATA)."

# ------------------------------------------------------------
# Update environment (always recreates)
# ------------------------------------------------------------
update: check
	@set -e; \
	if [ -n "$$prefix" ]; then \
		ENV_PREFIX="$$prefix"; \
	elif [ -s "$(ENV_METADATA)" ]; then \
		ENV_PREFIX=$$(cat "$(ENV_METADATA)"); \
	else \
		ENV_PREFIX="$$HOME/.conda/envs/$(ENV_NAME)"; \
	fi; \
	ENV_PREFIX=$$(realpath -m -- "$$ENV_PREFIX"); \
	echo "Recreating environment at $$ENV_PREFIX"; \
	if [ -d "$$ENV_PREFIX" ]; then \
		[ -d "$$ENV_PREFIX/conda-meta" ] || { echo "ERROR: Not a Conda environment: $$ENV_PREFIX"; exit 1; }; \
		conda remove --prefix "$$ENV_PREFIX" --all -y; \
	fi; \
	conda env create --prefix "$$ENV_PREFIX" --file "$(ENV_FILE)"; \
	chmod +x "$(SCRIPT_PATH)"; \
	printf '%s\n' "$$ENV_PREFIX" > "$(ENV_METADATA)"; \
	echo "Environment recreated."

# ------------------------------------------------------------
# Run ASTRA or generate a report
# ------------------------------------------------------------
run: EXTRA_PARAMS =
dry-run: EXTRA_PARAMS = --dry-run --cores 1
rocrate: EXTRA_PARAMS = --cores 1 --reporter rocrate --report-rocrate-metadata-only
rocrate-full: EXTRA_PARAMS = --cores 1 --reporter rocrate

run dry-run rocrate rocrate-full: check
	@set -e; \
	[ -s "$(ENV_METADATA)" ] || { echo "ERROR: Run make install first."; exit 1; }; \
	ENV_PREFIX=$$(cat "$(ENV_METADATA)"); \
	[ -d "$$ENV_PREFIX/conda-meta" ] || { echo "ERROR: Conda environment not found: $$ENV_PREFIX"; exit 1; }; \
	echo "Executing ASTRA target '$@'"; \
	conda run --no-capture-output --prefix "$$ENV_PREFIX" \
		bash "$(SCRIPT_PATH)" -p "$(EXTRA_PARAMS) $$p"

# ------------------------------------------------------------
# Clean/remove Conda environment
# ------------------------------------------------------------
clean: check
	@set -e; \
	if [ -s "$(ENV_METADATA)" ]; then \
		ENV_PREFIX=$$(cat "$(ENV_METADATA)"); \
		echo "Removing environment at $$ENV_PREFIX"; \
		if [ -d "$$ENV_PREFIX" ]; then \
			[ -d "$$ENV_PREFIX/conda-meta" ] || { echo "ERROR: Not a Conda environment: $$ENV_PREFIX"; exit 1; }; \
			conda remove --prefix "$$ENV_PREFIX" --all -y; \
		fi; \
		rm -f "$(ENV_METADATA)"; \
		echo "Environment removed."; \
	else \
		echo "No environment metadata found. Nothing to clean."; \
	fi
