# ASTRA configuration

ASTRA uses a YAML configuration file, two required tab-separated input
tables and an optional reheader table for client-level delivery.
The files in this directory are illustrative templates: replace the example
sample identifiers, BAM paths and reference resources with your own data
before running the workflow.

## 1. Configuration files

| File | Purpose |
| --- | --- |
| [config.yaml](config.yaml) | Input table paths, reference resources and tool parameters. |
| [samples.tsv](samples.tsv) | Samples to process and their associated sequencing units. |
| [units.tsv](units.tsv) | Input BAM files and their sample/unit identifiers. |
| [reheader.tsv](reheader.tsv) (optional) | Mapping from internal sample identifiers to client identifiers. |

`config.yaml`, `samples.tsv` and `units.tsv` are required. The reheader
table is required only if its path is configured. All supplied TSV files
must have the specified headers, actual tab separators and at least one
data row. Do not insert inline comments into the TSV files.

## 2. Main configuration: config.yaml

```yaml
samples: config/samples.tsv
units: config/units.tsv
reheader: config/reheader.tsv

resources:
  reference: "/path/to/reference/reference_genome.fasta"
  regions: "/path/to/reference/regions.bed"

params:
  deepVariant:
    model_type: "WES"

  vep:
    resources: "/path/to/vep_resources"
    reference_version: "hg19"
    cache_version: "109"
```

The configuration is validated against
[config.schema.yaml](../workflow/schemas/config.schema.yaml).
All keys shown above except `reheader` are required by the current schema.

### Input table paths

- `samples`: path to the sample table.
- `units`: path to the sequencing-unit table.
- `reheader` (optional): path to the identifier mapping table. Omit the key or
  set it to YAML `null` to skip delivery. A configured path must not be empty.

Use paths relative to the **run directory**, such as `config/samples.tsv`,
or absolute paths to external files. Files referenced through external
absolute paths are not automatically copied into the archived configuration.

### Reference resources

| Parameter | Description |
| --- | --- |
| `resources.reference` | Reference genome in FASTA format. Use a reference compatible with the input BAMs, with its FASTA index (`.fai`) and sequence dictionary (`.dict`) available. |
| `resources.regions` | BED file containing the genomic target intervals. Required for variant calling and hybrid-selection metrics. |
| `params.vep.resources` | Directory containing the local VEP cache and associated resources. |

Use absolute paths to external reference resources. The chromosome names
and assembly must be consistent across the BAMs, reference FASTA, target
BED and VEP cache.

### DeepVariant

Set `params.deepVariant.model_type` according to the sequencing technology.
The current configuration schema accepts the following models:

| Model | Sequencing data |
| --- | --- |
| `WGS` | Whole-genome sequencing. |
| `WES` | Whole-exome sequencing (default example). |
| `PACBIO` | PacBio sequencing. |
| `ONT_R104` | Oxford Nanopore R10.4 sequencing. |
| `HYBRID_PACBIO_ILLUMINA` | Combined PacBio and Illumina sequencing. |

Select a model supported by the DeepVariant container used in the workflow.
The BED and hybrid-selection metrics steps remain part of the current
workflow, even when a different calling model is selected.

### Variant annotation (VEP)

- `params.vep.reference_version`: assembly used for annotation. Accepted
  values are `hg19`, `hg38`, `GRCh37` and `GRCh38`. ASTRA maps
  `hg19` to `GRCh37` and `hg38` to `GRCh38`.
- `params.vep.cache_version`: VEP cache release identifier, expressed
  as a quoted string. The current [VEP environment](../workflow/envs/vep.yaml)
  installs Ensembl VEP 109.3; use the corresponding release 109 cache.

VEP runs offline with the specified local cache. Update the cache release
and the VEP environment together if changing the annotation software.

## 3. Samples table: samples.tsv

Each row identifies one biological sample. A sample may be associated with
one or more technical sequencing units.

| Column | Description |
| --- | --- |
| `sample` | Unique internal sample identifier. |
| `units` | Comma-separated list of the corresponding unit identifiers from the units table. |

```tsv
sample	units
SampleA	Flowcell1.L001.SampleA,Flowcell3.L000.SampleA
SampleB	Flowcell2.L002.SampleB
SampleC	Flowcell4.L001.SampleC
```

SampleA has two technical units, whereas SampleB and SampleC each have one.
The values in the `sample` column must match those in the units table
and, when delivery is enabled, the LIMS column of the reheader table.
Use non-empty, unique identifiers,
preferably alphanumeric names with no whitespace or path separators.

## 4. Units table: units.tsv

Each row links an input BAM file to a sample and a sequencing unit.
Multiple rows can share the same sample identifier; ASTRA merges their BAM
files into one sample-level BAM and indexes the result.

| Column | Description |
| --- | --- |
| `sample` | Sample identifier as defined in the samples table. |
| `unit` | Unique technical unit identifier. |
| `bam` | Absolute path to a pre-aligned, coordinate-sorted input BAM file. |

```tsv
sample	unit	bam
SampleA	Flowcell1.L001.SampleA	/abs_path/to/data/Flowcell1.L001.SampleA.bam
SampleB	Flowcell2.L002.SampleB	/abs_path/to/data/Flowcell2.L002.SampleB.bam
SampleA	Flowcell3.L000.SampleA	/abs_path/to/data/Flowcell3.L000.SampleA.bam
SampleC	Flowcell4.L001.SampleC	/abs_path/to/data/Flowcell4.L001.SampleC.bam
```

The example identifier convention is `flowcell.lane.sample`. The lane
`L000` may be used for an unknown or combined lane; ASTRA does not
require this naming convention.

Use the exact header `bam`, not `bam_path`. The current preprocessing
rule selects BAM files through the `sample` column in the units table.
Keep the unit list in the samples table consistent with those rows.
Separate input BAI and MD5 columns are not required by the current
configuration; ASTRA creates the index for the merged BAM.

## 5. Reheader table: reheader.tsv (optional)

When enabled, delivery requires a mapping from original sample identifiers
to client identifiers. To disable the delivery stage entirely, set:

```yaml
reheader: null
```

Alternatively, omit the key. No reheader TSV is needed in this mode.
The analysis results retain the original sample identifiers and remain in
`results/reads/`, `results/metrics/`, `results/calling/`, and
`results/annotation/`. Delivery-specific VCF indexes, the compressed
annotated VCF and the client-level output directory are not produced.
The native HTML report and RO-Crate can still be requested.

When a reheader path is supplied, use the following table format:

| Column | Description |
| --- | --- |
| `LIMS` | Original internal sample identifier from the samples table. |
| `Client` | Identifier used for the delivered files. |

```tsv
LIMS	Client
SampleA	C1234
SampleB	C5678
SampleC	C91011
```

Provide one mapping per sample and use unique client identifiers. If
delivery is needed without renaming, use the same sample name in both
columns (for example, `SampleA` mapped to `SampleA`).

The final outputs are organized under
`results/delivery/<Client>/` in the run directory. The mapping is used
for delivered BAM/VCF headers and file names, annotated TSV files and
metrics delivery, as implemented by the workflow rules.

## 6. Run directories and configuration archiving

The source workflow is separate from the analysis directory. ASTRA no longer
uses the legacy YAML settings `paths.workdir` and `paths.results_dir`.
Choose the run directory with the Makefile parameter `w`.

To use the configuration templates in this repository after editing them:

```bash
make dry-run w=analysis
make run w=analysis p="--cores 16"
```

The simple run name `analysis` resolves to `runs/analysis/` relative
to the ASTRA repository. An explicit run path is also supported.

For project-specific configuration, place the required files and, if used,
the optional reheader table together in a directory named `config/`:

```text
/path/to/project/
└── config/
    ├── config.yaml
    ├── samples.tsv
    ├── units.tsv
    └── reheader.tsv  # optional
```

From the ASTRA repository, run:

```bash
make dry-run w=/path/to/project/run1 c=/path/to/project/config/config.yaml
make run w=/path/to/project/run1 p="--cores 16"
```

On initialization, the launcher copies the selected configuration directory
and YAML to the run's `config/` directory. When `c` points to a YAML
outside a directory named `config/`, the launcher instead copies the
repository's configuration directory together with the selected YAML.
Use the recommended directory layout above to archive the matching tables.

A dry-run also initializes and archives the configuration of a new run.
Subsequent executions reuse the archived YAML and tables. If the
configuration changes, start a new run directory. The same run directory
must be retained for workflow resumption and report generation.

Results, logs, benchmarks, temporary files and Snakemake metadata are
stored under the run directory. On an HPC system, all inputs, references,
workflow files, software environments and the run directory must be
accessible from the execution nodes.

For installation, launcher options, cluster execution, HTML reporting and
RO-Crate provenance, see the [main ASTRA README](../README.md).
