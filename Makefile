# ============================================================
# ASTRA - Snakemake Variant Analysis Pipeline
# Makefile
# ============================================================

SHELL=/bin/bash

export PYTHONNOUSERSITE=1

ENV_NAME=astra
ENV_FILE=environment.yaml
ENV_METADATA=.astra_envpath
SCRIPT_PATH=run.astra.sh

# User can override install path: make install prefix=/path/to/env
prefix ?=
p ?=
w ?=
c ?=
P ?=
s ?=
export prefix p w c P s

.PHONY: help check install update clean run dry-run report rocrate rocrate-full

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
	@echo "  make report w=<run>           Generate Snakemake HTML report"
	@echo "  make rocrate w=<run>          Generate RO-Crate metadata only"
	@echo "  make rocrate-full w=<run>     Generate complete RO-Crate"
	@echo ""
	@echo "Run parameters:"
	@echo '    w=<run>      Run name or directory'
	@echo '    c=<config>   Config file'
	@echo '    P=<profile>  Snakemake profile'
	@echo '    s=<file>     Snakefile'
	@echo '    p="params"   Extra Snakemake parameters'
	@echo ""
	@echo "Examples:"
	@echo "    make install"
	@echo "    make install prefix=/opt/envs/astra"
	@echo '    make run w=test p="--cores 16"'
	@echo '    make run w=test P=profiles/drmaa'
	@echo "    make rocrate w=test"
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
dry-run: EXTRA_PARAMS = --cores 1 --dry-run
report: EXTRA_PARAMS = --cores 1 --report report.html
rocrate: EXTRA_PARAMS = --cores 1 --reporter rocrate --report-rocrate-metadata-only
rocrate-full: EXTRA_PARAMS = --cores 1 --reporter rocrate

run dry-run report rocrate rocrate-full: check
	@set -e; \
	if [[ "$@" == report || "$@" == rocrate || "$@" == rocrate-full ]]; then \
		[ -n "$$w" ] || { echo "ERROR: Specify w=<existing run>."; exit 1; }; \
	fi; \
	args=(); \
	if [ -n "$$w" ]; then args+=(-w "$$w"); fi; \
	if [ -n "$$c" ]; then args+=(-c "$$c"); fi; \
	if [ -n "$$P" ]; then args+=(-P "$$P"); fi; \
	if [ -n "$$s" ]; then args+=(-s "$$s"); fi; \
	echo "Executing ASTRA target '$@'"; \
	bash "$(SCRIPT_PATH)" "$${args[@]}" -p "$(EXTRA_PARAMS) $$p"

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
