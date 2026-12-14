# Running ASTRA with Snakemake

ASTRA uses Snakemake to build the execution plan, resolve rule dependencies
and manage software environments. The recommended entry point is the
Makefile, which invokes the ASTRA launcher (`run.astra.sh`).

## Installation

The development branch uses Snakemake 9.27.2 and Python 3.12. Install Conda,
GNU Make and Git on a Linux system; Apptainer must be usable on the
execution nodes. The management environment is defined in
[environment.yaml](../environment.yaml), and rule-specific environments
are defined in [workflow/envs/](../workflow/envs/).

From the repository directory, after cloning the development branch:

```bash
git clone --branch dev https://github.com/solida-core/astra.git
cd astra
make install
```

For a custom environment location:

```bash
make install prefix=/path/to/envs/astra
```

The launcher automatically activates the installed environment using the
path stored in `.astra_envpath`. Snakemake manages the additional Conda
environments and the DeepVariant Apptainer image when needed.

## Prepare and execute an analysis

Edit the [configuration files](../config/README.md) to specify the samples,
sequencing units, reference resources and optional delivery identifiers.
Set `reheader: null` or omit the key to skip the delivery stage. Input BAM
files and the required genome and annotation resources must already be
available.

From the repository root:

```bash
make dry-run w=analysis
make run w=analysis p="--cores 16"
```

The dry-run builds the directed acyclic graph (DAG), checks dependencies,
and lists the jobs required to produce the outputs selected by the
`all` rule. It does not execute workflow jobs. On the first invocation,
it also creates the run directory and archives the configuration.

A named run such as `analysis` is stored under `runs/analysis/`. For a
project-specific configuration and explicit run directory:

```bash
make dry-run w=/path/to/project/run1 c=/path/to/project/config/config.yaml
make run w=/path/to/project/run1 p="--cores 16"
```

Subsequent executions reuse the archived configuration. The launcher
enables both Conda and Apptainer and resolves the required bind paths.

## Cluster execution

Use a Snakemake 9-compatible profile to select a cluster executor and
configure its resources:

```bash
make dry-run w=analysis P=/path/to/profile
make run w=analysis P=/path/to/profile
```

Ensure that resources requested from the scheduler match the threads used
by the workflow rules. All execution nodes must be able to access the
workflow, input data, reference resources, environment and run directory.
The supplied environment includes the DRMAA executor plugin for compatible
schedulers. Other executors can be installed as required.

## Visualize the workflow

See the [rule-level dependency diagram](astra_workflow.md#workflow-graph)
for an overview of ASTRA. Snakemake can also generate a DAG for the
actual samples and target files in a configured run. Graphviz must be
installed separately to render the DOT representation.

After initializing the run with `make dry-run w=analysis`, execute these
commands from the ASTRA repository root:

```bash
ASTRA_DIR="$(pwd -P)"
conda activate "$(cat "$ASTRA_DIR/.astra_envpath")"

(
  cd "$ASTRA_DIR/runs/analysis"
  snakemake \
    --snakefile "$ASTRA_DIR/workflow/Snakefile" \
    --configfile config/config.yaml \
    --cores 1 --forceall --dag dot | dot -Tpng > astra-dag.png
)
```

Use the actual run directory instead of `runs/analysis` for an external
run. The parameter `--forceall` displays the complete job graph, including
jobs for which outputs already exist; it does not execute the jobs in
this visualization command. To generate a compact rule-level graph,
replace `--dag dot` with `--rulegraph dot`.

The job-level DAG can contain sample or client identifiers. Review it
before sharing it publicly. The diagram included in this repository is
a rule-level schematic without sample identifiers.

## Reporting

After a successful run, with or without delivery:

```bash
make report w=analysis
make rocrate w=analysis
```

The HTML report and metadata-only RO-Crate are generated inside the run
directory. To request a complete RO-Crate archive, use
`make rocrate-full w=analysis`. Preserve the archived configuration,
workflow metadata and files needed by the report. Complete packaging can
include large and potentially sensitive datasets.

See the [main README](../README.md#reporting-and-provenance) for the current
RO-Crate implementation, validation status and reporting considerations.

## Test optional delivery

With the ASTRA management environment active, execute the regression tests
from the repository root:

```bash
python tests/test_optional_delivery.py
```

The tests use synthetic input placeholders and Snakemake dry-runs to verify
both delivery modes and reject invalid reheader configurations. They do
not execute any bioinformatics tools.

## Additional options

```bash
make help
./run.astra.sh -h
```

For additional Snakemake options, activate the management environment and
use `snakemake --help` or the
[Snakemake command-line documentation](https://snakemake.readthedocs.io/en/v9.27.0/executing/cli.html).
