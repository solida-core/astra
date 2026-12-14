# ASTRA workflow

**ASTRA** (Advanced Snakemake Pipeline for Thorough Variant Analysis)
processes pre-aligned BAM files to call and annotate small genomic variants,
collect hybrid-selection metrics and optionally prepare sample-level deliverables.

The workflow is particularly suited to targeted sequencing and whole-exome
sequencing (WES). DeepVariant is a germline small-variant caller; running
it on tumor-derived BAMs does not establish that the called variants are
somatic. ASTRA does not include tumor-normal somatic classification.

## Workflow graph

![ASTRA rule-level dependency graph](images/astra.png)

This schematic summarizes the dependencies between Snakemake rules with
optional delivery enabled. When no reheader path is configured, all four
`delivery_*` rules and their dependencies to `all` are absent from the DAG.
Sample-level jobs are represented once, without sample or client
identifiers. The BED-to-interval-list conversion is shared by the metrics
jobs. The sample-specific calling and metrics branches can proceed
independently after BAM preprocessing. Solid arrows indicate data
dependencies or final delivery targets; dashed arrows indicate intermediate
outputs explicitly requested by the `all` rule.

The editable Graphviz source is provided in [astra.dot](images/astra.dot).
For a job-level DAG of a particular run, see
[workflow visualization](astra_snakemake.md#visualize-the-workflow).

## Analysis steps

### 1. BAM preprocessing

The `preprocessing` rule uses SAMtools to merge the BAM files associated
with a sample and index the merged BAM. The input BAMs must be aligned
to the configured reference and should be coordinate-sorted. ASTRA does
not perform read alignment or recalibration.

### 2. Hybrid-selection metrics

The `BedToIntervalList` rule converts the target BED into a Picard interval
list using the reference. For each merged BAM, `CollectHsMetrics` then
computes hybrid-selection metrics with GATK/Picard. These characterize
target coverage and capture efficiency.

### 3. Variant calling

The `call_variants` rule uses
[DeepVariant](https://github.com/google/deepvariant) to call small variants
within the configured genomic regions. It uses the sequencing model
specified in the YAML configuration. The number of shards is derived from
the rule's allocated threads.

DeepVariant 1.6.1 runs inside an Apptainer container.

### 4. Variant annotation

[Ensembl VEP](https://www.ensembl.org/info/docs/tools/vep/index.html)
annotates the called variants through two independent rules:
`vep2vcf` for VCF format and `vep2tsv` for tabular format. The current
workflow uses VEP 109.3 with a matching local release 109 cache in offline
mode. Annotation resources must use the same genome assembly as the
reference and BAM files.

### 5. Delivery (optional)

When a reheader path is configured, the delivery rules prepare final sample-level files using the mapping
provided in the reheader table. They update BAM read-group sample
identifiers and VCF headers, prepare the annotated TSV and metrics file,
and produce BAM and compressed VCF indexes.

| Rule | Deliverables |
| --- | --- |
| `delivery_bam` | BAM and BAI. |
| `delivery_calling` | Compressed variant-call VCF and TBI. |
| `delivery_annotation` | Compressed annotated VCF and TBI, and annotated TSV. |
| `delivery_metrics` | Hybrid-selection metrics. |

The `all` rule always requests the preprocessing, calling, metrics and
annotation targets, and requests delivery targets only when enabled.
To skip delivery, set `reheader: null` or omit the key. This preserves the
original analysis outputs and identifiers. In that case, the delivery-specific
TBI files, compressed annotated VCF and client-level output directory
are not produced.

## Output organization

All output paths are relative to the selected run directory.

| Directory | Contents |
| --- | --- |
| `results/reads/` | Merged BAM files and indexes. |
| `results/metrics/` | Interval list and hybrid-selection metrics. |
| `results/calling/` | Variant calls in compressed VCF format and DeepVariant intermediates. |
| `results/annotation/` | Annotated VCF and TSV files. |
| `results/delivery/<client>/` | Optional final files organized by client identifier. |
| `logs/` | Rule-specific logs. |
| `benchmarks/` | Rule-specific execution measurements. |

ASTRA also supports a native Snakemake HTML report and RO-Crate
provenance reports. Reporting instructions and the implementation status
are described in the [main README](../README.md#reporting-and-provenance).

See also [user files](user_files.md), [reference files](reference_files.md)
and [pipeline usage](pipeline_usage.md).
