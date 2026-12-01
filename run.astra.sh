#!/usr/bin/env bash
# ====================================================
# ASTRA Snakemake launcher
# ====================================================
set -euo pipefail

# Prevent interference from user-installed Python packages
export PYTHONNOUSERSITE=1

PROJECT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
RUNS_DIR="$PROJECT_DIR/runs"
ENV_NAME=astra
ENV_METADATA="$PROJECT_DIR/.astra_envpath"
SNAKE_FILE="$PROJECT_DIR/workflow/Snakefile"
CONFIG_FILE=""
RUN_DIR=""
PROFILE=""
DRYRUN=false
SM_PARAMETERS=""

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
usage() {
    cat <<USAGE
Usage: $(basename "$0") [-h] [-n] [-s SNAKEFILE] [-c CONFIG_FILE] [-w WORKDIR] [-P PROFILE] [-p "parameters"] [-- additional arguments]

    -h              Show this help message
    -n              Dry-run mode
    -s SNAKEFILE    Snakefile (default: workflow/Snakefile)
    -c CONFIG_FILE  Config file (default: config/config.yaml)
    -w WORKDIR      Run name under runs/, or an explicit path
                    Default: runs/<timestamp>/ (new execution only)
                    Reports require an existing run directory
    -P PROFILE      Snakemake profile name or path
    -p PARAMETERS   Extra Snakemake parameters (shell-style quoting, no expansion)

Examples:
    $(basename "$0") -w test -p '--cores 16'
    $(basename "$0") -w test -n -p '--cores 1'
    $(basename "$0") -w test -p '--cores 1 --reporter rocrate --report-rocrate-metadata-only'
USAGE
}

while getopts ':hns:c:w:P:p:' option; do
    case "$option" in
        h) usage; exit 0 ;;
        n) DRYRUN=true ;;
        s) SNAKE_FILE=$OPTARG ;;
        c) CONFIG_FILE=$OPTARG ;;
        w) RUN_DIR=$OPTARG ;;
        P) PROFILE=$OPTARG ;;
        p) SM_PARAMETERS=$OPTARG ;;
        :) die "Missing argument for -$OPTARG" ;;
        \?) die "Unknown option: -$OPTARG" ;;
    esac
done
shift $((OPTIND - 1))

# ------------------------------------------------------------
# Activate the installed Conda environment (also supports conda run)
# ------------------------------------------------------------
if [[ -s "$ENV_METADATA" ]]; then
    ENVPATH=$(cat -- "$ENV_METADATA")
    [[ -d "$ENVPATH/conda-meta" ]] || die "Environment not found: $ENVPATH (run make install)"
    if [[ ${CONDA_PREFIX:-} != "$ENVPATH" ]]; then
        command -v conda >/dev/null || die 'Conda not found'
        eval "$(conda shell.bash hook)"
        conda activate "$ENVPATH"
    fi
else
    command -v conda >/dev/null || die 'Conda not found (run make install)'
    eval "$(conda shell.bash hook)"
    conda activate "$ENV_NAME"
fi
for tool in python snakemake yq apptainer; do
    command -v "$tool" >/dev/null || die "Required executable not found: $tool"
done

# ------------------------------------------------------------
# Parse extra parameters without eval; preserve quoted arguments
# ------------------------------------------------------------
# Empty arrays require guarded expansion with nounset on Bash 4.2.
EXTRA_ARGS=()
if [[ -n "$SM_PARAMETERS" ]]; then
    PARAM_FILE=$(mktemp)
    trap 'rm -f -- "$PARAM_FILE"' EXIT
    python - "$SM_PARAMETERS" > "$PARAM_FILE" <<'PY'
import shlex
import sys
try:
    for arg in shlex.split(sys.argv[1]):
        sys.stdout.buffer.write(arg.encode() + b"\0")
except ValueError as exc:
    sys.exit(f"Invalid Snakemake parameters: {exc}")
PY
    # Read NUL-delimited arguments (compatible with Bash 4.2).
    while IFS= read -r -d '' arg; do
        EXTRA_ARGS+=("$arg")
    done < "$PARAM_FILE"
    rm -f -- "$PARAM_FILE"
    trap - EXIT
fi
if (($#)); then
    EXTRA_ARGS+=("$@")
fi
REPORT_MODE=false
for arg in ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}; do
    case "$arg" in
        --report|--report=*|--reporter|--reporter=*) REPORT_MODE=true ;;
        -n|--dryrun|--dry-run) DRYRUN=true ;;
        --directory|--directory=*|-d|-d?*|--snakefile|--snakefile=*|-s|-s?*|--configfile|--configfile=*|--configfiles|--configfiles=*)
            die 'Use launcher options -w, -s and -c instead of overriding the run directory, Snakefile or config file' ;;
    esac
done
if $REPORT_MODE; then
    [[ -n "$RUN_DIR" ]] || die 'Report generation requires -w pointing to an existing run'
    ! $DRYRUN || die 'Dry-run and report modes cannot be combined'
fi

# ------------------------------------------------------------
# Resolve workflow and run directories
# ------------------------------------------------------------
[[ -f "$SNAKE_FILE" ]] || die "Snakefile not found: $SNAKE_FILE"
SNAKEFILE_PATH=$(realpath -- "$SNAKE_FILE")
if [[ -z "$RUN_DIR" ]]; then
    RUN_DIR="$RUNS_DIR/$(date +%F_%H%M%S)"
    [[ ! -e "$RUN_DIR" ]] || die "Run already exists: $RUN_DIR; specify -w"
elif [[ "$RUN_DIR" != */* && "$RUN_DIR" != . && "$RUN_DIR" != .. ]]; then
    RUN_DIR="$RUNS_DIR/$RUN_DIR"
fi
RUN_DIR_PATH=$(realpath -m -- "$RUN_DIR")
RUN_CONFIG_DIR="$RUN_DIR_PATH/config"
CONFIG_USED="$RUN_CONFIG_DIR/config.yaml"

# Resolve an explicit config relative to the invocation directory.
if [[ -n "$CONFIG_FILE" ]]; then
    [[ -f "$CONFIG_FILE" ]] || die "Config file not found: $CONFIG_FILE"
    CONFIG_FILE=$(realpath -- "$CONFIG_FILE")
fi
if [[ -f "$CONFIG_USED" ]]; then
    if [[ -n "$CONFIG_FILE" ]] && ! cmp -s -- "$CONFIG_FILE" "$CONFIG_USED"; then
        die "Run already has a different configuration: $CONFIG_USED; choose a new -w"
    fi
    echo "Reusing run configuration: $CONFIG_USED"
else
    ! $REPORT_MODE || die "Existing run configuration not found: $CONFIG_USED"
    [[ ! -d "$RUN_DIR_PATH/.snakemake" ]] || die 'Existing Snakemake metadata found without archived config; restore the original configuration'
    [[ ! -e "$RUN_CONFIG_DIR" ]] || die "Incomplete run configuration directory: $RUN_CONFIG_DIR"
    CONFIG_FILE=${CONFIG_FILE:-$PROJECT_DIR/config/config.yaml}
    [[ -f "$CONFIG_FILE" ]] || die "Config file not found: $CONFIG_FILE"
    # Copy the project config folder, or a separate config/ directory.
    SOURCE_CONFIG_DIR="$PROJECT_DIR/config"
    if [[ $(basename -- "$(dirname -- "$CONFIG_FILE")") == config ]]; then
        SOURCE_CONFIG_DIR=$(dirname -- "$CONFIG_FILE")
    fi
    [[ -d "$SOURCE_CONFIG_DIR" ]] || die "Config directory not found: $SOURCE_CONFIG_DIR"
    mkdir -p -- "$RUN_CONFIG_DIR"
    cp -a -- "$SOURCE_CONFIG_DIR/." "$RUN_CONFIG_DIR/"
    cp -- "$CONFIG_FILE" "$CONFIG_USED"
fi

# ------------------------------------------------------------
# Validate the configuration and resolve Apptainer bind paths
# ------------------------------------------------------------
config_value() {
    local value
    value=$(yq -r "$1" "$CONFIG_USED")
    [[ -n "$value" && "$value" != null ]] || die "Missing configuration key: $1"
    printf '%s\n' "$value"
}
# Relative paths in the YAML are interpreted from the run directory.
run_path() {
    if [[ "$1" == /* ]]; then printf '%s\n' "$1";
    else printf '%s\n' "$RUN_DIR_PATH/$1"; fi
}
for key in samples units reheader; do
    TSV=$(run_path "$(config_value ".$key")")
    [[ -s "$TSV" ]] || die "Missing or empty $key file: $TSV"
done
# Use workflow.basedir for code resources,
# and fixed, run-relative directories for generated files.
WORKFLOW_DIR=$(dirname -- "$SNAKEFILE_PATH")
[[ -d "$WORKFLOW_DIR/envs" ]] || die "Workflow environments directory not found: $WORKFLOW_DIR/envs"
REFFILE=$(run_path "$(config_value '.resources.reference')")
BEDFILE=$(run_path "$(config_value '.resources.regions')")
VEP_DIR=$(run_path "$(config_value '.params.vep.resources')")
RESULTS_DIR="$RUN_DIR_PATH/results"

# Bind the entire run directory (results, logs, benchmarks, tmp, config),
# plus the external reference, BED and VEP resources.
# Snakemake creates the output directories as needed.
BIND_DIRS=()
APPTAINER_ARGS=""
for dir in "$RUN_DIR_PATH" "$(dirname -- "$REFFILE")" "$(dirname -- "$BEDFILE")" "$VEP_DIR"; do
    [[ -d "$dir" ]] || die "Bind directory not found: $dir"
    dir=$(realpath -- "$dir")
    [[ "$dir" != / ]] || die 'Refusing to bind the filesystem root; configure a dedicated resource or run directory'
    [[ ! "$dir" =~ [[:space:],:] ]] || die "Unsupported character in Apptainer bind path: $dir"
    duplicate=false
    for existing in ${BIND_DIRS[@]+"${BIND_DIRS[@]}"}; do
        if [[ "$existing" == "$dir" ]]; then duplicate=true; break; fi
    done
    if ! $duplicate; then
        BIND_DIRS+=("$dir")
        APPTAINER_ARGS+=" --bind $dir"
    fi
done

# Resolve explicit profile paths before changing the working directory.
PROFILE_ARGS=()
if [[ -n "$PROFILE" ]]; then
    if [[ -e "$PROFILE" ]]; then PROFILE=$(realpath -- "$PROFILE"); fi
    PROFILE_ARGS=(--profile "$PROFILE")
fi
DRYRUN_ARGS=()
if $DRYRUN; then DRYRUN_ARGS=(--dry-run); fi

# ------------------------------------------------------------
# Summary and Snakemake execution
# ------------------------------------------------------------
printf '\n===============================================\n'
printf '           ASTRA Snakemake launcher\n'
printf '===============================================\n'
printf 'Environment     : %s\n' "${CONDA_PREFIX:-$ENV_NAME}"
printf 'Run directory   : %s\n' "$RUN_DIR_PATH"
printf 'Config file     : %s\n' "$CONFIG_USED"
printf 'Snakefile       : %s\n' "$SNAKEFILE_PATH"
printf 'Workflow dir    : %s\n' "$WORKFLOW_DIR"
printf 'Results         : %s\n' "$RESULTS_DIR"
printf 'Profile         : %s\n' "${PROFILE:-none}"
printf 'Dry-run         : %s\n' "$DRYRUN"
printf 'Report mode     : %s\n' "$REPORT_MODE"
printf 'Apptainer binds : %s\n' "$APPTAINER_ARGS"
printf 'Extra params    :'; if [[ ${EXTRA_ARGS[0]+set} ]]; then printf ' %q' ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}; else printf ' none'; fi
printf '\n===============================================\n\n'

cd -- "$RUN_DIR_PATH"
snakemake \
    --snakefile "$SNAKEFILE_PATH" \
    --directory "$RUN_DIR_PATH" \
    --configfile "$CONFIG_USED" \
    --use-conda \
    --use-apptainer \
    --apptainer-args "$APPTAINER_ARGS" \
    --printshellcmds \
    --restart-times 1 \
    --latency-wait 120 \
    --jobname 'astra.{rulename}.{jobid}' \
    ${PROFILE_ARGS[@]+"${PROFILE_ARGS[@]}"} \
    ${DRYRUN_ARGS[@]+"${DRYRUN_ARGS[@]}"} \
    ${EXTRA_ARGS[@]+"${EXTRA_ARGS[@]}"}

printf '\nASTRA command completed.\n'
