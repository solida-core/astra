# Snakemake workflow: ASTRA

[![Snakemake](https://img.shields.io/badge/snakemake-9.27.2-brightgreen.svg)](https://snakemake.github.io/)
[![License](https://img.shields.io/badge/license-GPL--3.0-blue.svg)](LICENSE)

**ASTRA** (Advanced Snakemake Pipeline for Thorough Variant Analysis) is a
Snakemake workflow for variant calling and annotation from pre-aligned BAM files,
with support for merging sequencing units, collecting hybrid-selection metrics,
and optionally preparing sample-level deliverables.

ASTRA is part of the [solida-core](https://github.com/solida-core) collection
of Snakemake workflows developed and maintained at [CRS4](https://www.crs4.it).

<p align="center">
  <img src="https://www.crs4.it/wp-content/uploads/2024/03/CRS4-logo-t.png" width="200" alt="CRS4"/>
</p>

## Workflow overview

| Step | Tool | Description |
| --- | --- | --- |
| Preprocessing | SAMtools | Merge BAM files belonging to the same sample and index the merged BAM. |
| Metrics | GATK / Picard | Convert target regions to an interval list and collect hybrid-selection metrics. |
| Variant calling | [DeepVariant](https://github.com/google/deepvariant) | Call small variants using the selected sequencing model. |
| Variant annotation | [Ensembl VEP](https://www.ensembl.org/info/docs/tools/vep/index.html) | Annotate variants in VCF and tabular formats using a local cache. |
| Delivery (optional) | SAMtools, BCFtools, BGZIP, Tabix, rsync | Apply client sample identifiers and prepare indexed BAM and VCF files, annotations and metrics. |

The workflow is particularly suited to targeted sequencing and whole-exome
sequencing (WES). DeepVariant is a germline small-variant caller; running it on
tumor-derived BAM files does not establish that the detected variants are somatic.
ASTRA does not include tumor-normal somatic classification.

## Requirements

- Linux with Bash, GNU Make, Git and Conda (e.g. Miniconda).
- A working Apptainer runtime, including the permissions and kernel support
  needed to execute containers.
- Network access for the initial installation, Conda rule environments and
  container downloads, unless these resources have been prepared in advance.
- Adequate storage for BAM files, intermediate results, software environments
  and container images.

The workflow management environment is defined in
[`environment.yaml`](environment.yaml). The current development branch pins
Snakemake 9.27.2, Python 3.12, Snakedeploy 0.17.1 and Apptainer 1.5.4. It
also includes the DRMAA executor plugin, `yq` and the RO-Crate report plugin.
Rule-specific Conda environments are defined in
[`workflow/envs/`](workflow/envs/); DeepVariant 1.6.1 runs in an Apptainer
container.

## Quick start

### 1. Install ASTRA

Clone the development branch described by this README:

```bash
git clone --branch dev https://github.com/solida-core/astra.git
cd astra
make install
```

By default, the Conda environment is created at `$HOME/.conda/envs/astra`.
To use a different installation location:

```bash
make install prefix=/path/to/envs/astra
```

The environment path is stored in `.astra_envpath` and the launcher activates
it automatically. Manual activation is not required for the Makefile targets.

### 2. Configure an analysis

Prepare the YAML configuration and two required TSV files under `config/`,
or in a separate project-specific directory named `config/`. Add the
optional reheader table when client-level delivery is needed.

| File | Purpose | Required columns |
| --- | --- | --- |
| `config.yaml` | Input table paths, reference resources and tool parameters | — |
| `samples.tsv` | Samples and their associated sequencing units | `sample`, `units` |
| `units.tsv` | Technical units and corresponding input BAM files | `sample`, `unit`, `bam` |
| `reheader.tsv` (optional) | Mapping from internal (LIMS) to client identifiers | `LIMS`, `Client` |

`samples.tsv` and `units.tsv` are always required. The optional
`reheader.tsv` is required only when its path is configured. All supplied
TSV files must be non-empty and **tab-separated**. Use the exact column
names shown above, in particular `bam` (not `bam_path`). BAM paths should
be absolute. Use unique sample and unit identifiers; when delivery is
enabled, provide a unique client identifier for each sample. To deliver
files without renaming, use the same identifier in both reheader columns.

For example, for one sample with two sequencing units:

**`samples.tsv`**

```tsv
sample	units
SampleA	Flowcell1.L001.SampleA,Flowcell2.L001.SampleA
```

**`units.tsv`**

```tsv
sample	unit	bam
SampleA	Flowcell1.L001.SampleA	/path/to/data/sampleA.run1.bam
SampleA	Flowcell2.L001.SampleA	/path/to/data/sampleA.run2.bam
```

**`reheader.tsv` (optional)**

```tsv
LIMS	Client
SampleA	ClientA
```

**`config.yaml`**

```yaml
samples: config/samples.tsv
units: config/units.tsv
reheader: config/reheader.tsv

resources:
  reference: /path/to/reference/hg19.fa
  regions: /path/to/reference/targets.bed

params:
  deepVariant:
    model_type: WES
  vep:
    resources: /path/to/vep_resources
    reference_version: hg19
    cache_version: "109"
```

To skip the entire delivery stage, set `reheader: null` or omit the
`reheader` key. The workflow retains its preprocessing, metrics, calling and
annotation outputs under the original sample identifiers. No mapping file
is required. A non-null reheader path must point to a valid mapping table.

The input BAM files should be coordinate-sorted and must be compatible with
the specified reference genome.
Prepare the reference FASTA with its FASTA index (`.fai`) and sequence
dictionary (`.dict`) for the calling and metrics steps. Target regions in BED
format are required by the current workflow. The VEP assembly and cache release
must match the reference and the installed VEP version (109.3 in the current
rule environment; use the corresponding release 109 cache).

The configuration schema is available at
[`workflow/schemas/config.schema.yaml`](workflow/schemas/config.schema.yaml).
See also [configuration details](config/README.md) for additional background;
where older examples differ, follow the current schema and the examples above.

### 3. Dry-run and execute

From the ASTRA repository directory:

```bash
make dry-run w=analysis
make run w=analysis p="--cores 16"
```

The first command validates the configuration and builds the execution plan
without executing rule jobs. It also initializes the run directory and archives
the configuration. The second runs the workflow locally with up to 16 cores.

For a separate project configuration and run directory:

```bash
make dry-run w=/path/to/project/run1 c=/path/to/project/config/config.yaml
make run w=/path/to/project/run1 p="--cores 16"
```

The launcher enables both Conda and Apptainer software deployment, resolves
bind paths for the run and reference resources, and activates the installed
environment.

### 4. Run on a cluster

ASTRA supports Snakemake execution profiles. The management environment
includes the DRMAA executor plugin as an option for compatible HPC schedulers.

```bash
make dry-run w=analysis P=/path/to/profile
make run w=analysis P=/path/to/profile
```

Configure the executor, job limits and rule-specific resources in the profile.
For example, `--set-threads call_variants=32` can set DeepVariant to use 32
shards when an appropriate allocation is available:

```bash
make run w=analysis P=/path/to/profile p="--set-threads call_variants=32"
```

The thread allocations for **all** rules must agree with the resources requested
from the scheduler. DRMAA also requires a working scheduler installation and its
DRMAA library. Other executor plugins may be installed and selected through an
appropriate profile; see the [Snakemake Plugin Catalog](https://snakemake.github.io/snakemake-plugin-catalog/).

The ASTRA source tree, environment, run directory, input BAMs and reference
resources must be accessible from the execution nodes. Apptainer must work
on nodes executing containerized jobs. For Snakemake 9, use a compatible
profile rather than legacy Snakemake 8 options.

## Run organization

The workflow source directory and each analysis run are separate. A simple run
name such as `w=analysis` resolves to `runs/analysis/` inside the repository.
An explicit path can be used instead. If `w` is omitted for a new execution,
the launcher creates a timestamped directory under `runs/`.

```text
runs/analysis/
├── config/                  # archived configuration files
├── results/
│   ├── reads/               # merged BAMs and indexes
│   ├── metrics/             # hybrid-selection metrics
│   ├── calling/             # DeepVariant variant calls
│   ├── annotation/          # annotated VCF and TSV
│   └── delivery/            # optional client-level deliverables
├── logs/                    # rule-specific logs
├── benchmarks/              # rule-specific execution measurements
├── tmp/                     # temporary files
└── .snakemake/              # workflow state and execution metadata
```

The launcher copies the configuration directory and selected YAML file when a
run is initialized. Relative paths in `config.yaml` are resolved against
the run directory. To archive project-specific input tables alongside the
YAML, keep them together in a directory named `config/` before starting
the run. Absolute external paths are also supported, but those files remain
external and should be preserved separately.

When reusing a run directory, ASTRA uses the archived configuration. Specify a
new run directory for changed configurations rather than modifying the
configuration of a completed run. The old `paths.workdir` and
`paths.results_dir` configuration keys are no longer used.

## Results

When delivery is enabled, final deliverables are grouped by client identifier
under `results/delivery/<client>/`.

| Output | Description |
| --- | --- |
| `<client>.bam`, `<client>.bam.bai` | BAM file with updated sample identifier and index. |
| `<client>.vcf.gz`, `<client>.vcf.gz.tbi` | Compressed variant calls and index. |
| `<client>.annotated.vcf.gz`, `<client>.annotated.vcf.gz.tbi` | Compressed annotated variants and index. |
| `<client>.annotated.tsv` | Tabular variant annotations. |
| `<client>.hsmetrics.dat` | Hybrid-selection metrics. |

With delivery disabled, results remain in `results/reads/`,
`results/metrics/`, `results/calling/` and `results/annotation/`. ASTRA
still produces the merged BAM and BAI, DeepVariant VCF.gz, annotated VCF
(uncompressed), annotated TSV and hybrid-selection metrics. Delivery-specific
files, including the TBI indexes and compressed annotated VCF, are not
generated by this mode.

## Reporting and provenance

Generate reports after a successful workflow execution in either mode, using the same run
directory and archived configuration. Keep the workflow source, declared
inputs and outputs, and the `.snakemake/` metadata available.

### Snakemake HTML report

```bash
make report w=analysis
```

This creates `report.html` in the run directory, with workflow topology,
runtime statistics and available execution information.

### RO-Crate

ASTRA integrates the
[Snakemake RO-Crate report plugin](https://github.com/snakemake/snakemake-report-plugin-rocrate).
The current environment pins the plugin to commit `acb1f547` (rather than
the original 0.1.0 release) and `roc-validator==0.14.0`.

To generate a metadata-only RO-Crate:

```bash
make rocrate w=analysis
```

This writes `ro-crate-metadata.json` in the run directory without copying
the data files. The descriptor records workflow and run provenance and
references existing files; it is not a self-contained data archive.

To generate a complete RO-Crate ZIP archive:

```bash
make rocrate-full w=analysis
```

The complete archive can include large declared input and output files.
Check storage availability and review any confidential data, sample
identifiers and internal paths before sharing either type of crate.

Additional metadata may be passed to the plugin:

```bash
make rocrate w=analysis p='--report-rocrate-run-name "ASTRA analysis"'
```

The Makefile defaults to one core for reporting. To mitigate known report-time
thread scaling in the RO-Crate plugin, reproduce the effective thread
allocations of the original execution, including the same relevant
`--set-threads` overrides. For a local run executed with 16 cores:

```bash
make rocrate w=analysis p="--cores 16"
```

**Development status:** metadata-only generation and validation against
Provenance Run Crate 0.6 have been tested using ASTRA and Snakemake 9.27.2.
RO-Crate provenance is still being evaluated, including recorded shell
commands, container information, file-format identification and timestamps
from remote executors. The full crate target is provided, but is not yet
validated in the same way. A successful schema/profile validation does
not by itself guarantee complete or accurate execution provenance.

## Makefile reference

| Target | Description |
| --- | --- |
| `make help` | Display usage and available options. |
| `make install` | Create the management environment. |
| `make update` | Remove and recreate the management environment from the environment definition. |
| `make clean` | Remove the registered management environment. |
| `make dry-run` | Build and inspect the execution plan. |
| `make run` | Execute or resume the workflow. |
| `make report` | Generate an HTML report. |
| `make rocrate` | Generate metadata-only RO-Crate. |
| `make rocrate-full` | Generate a complete RO-Crate archive. |

Execution and report options:

| Argument | Meaning |
| --- | --- |
| `w=<run>` | Run name or explicit run directory (required for reports). |
| `c=<config>` | Path to the configuration YAML. |
| `P=<profile>` | Snakemake profile name or path. |
| `s=<file>` | Alternative Snakefile. |
| `p="parameters"` | Additional Snakemake command-line arguments. |
| `prefix=<path>` | Environment location for installation or update. |

Both `make update` and `make clean` remove the existing management environment;
any packages installed manually in that environment will be lost.

The launcher can also be used directly:

```bash
./run.astra.sh -w analysis -p '--cores 16'
./run.astra.sh -h
```

## Authors, citation and license

- Rossano Atzeni ([@ratzeni](https://github.com/ratzeni))

If you use ASTRA in research, please cite the
[original repository](https://github.com/solida-core/astra) and identify the
release, tag or commit used for the analysis.

ASTRA is distributed under the GNU General Public License, version 3.
See [LICENSE](LICENSE).

The workflow is also listed in the
[Snakemake Workflow Catalog](https://snakemake.github.io/snakemake-workflow-catalog?usage=solida-core/astra).
