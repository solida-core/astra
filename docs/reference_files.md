# Reference files and annotation resources

ASTRA requires local reference resources consistent with the coordinate
system and assembly used in the input BAM files. Specify them in
[config.yaml](../config/config.yaml).

## Required resources

| Resource | Configuration key | Requirements |
| --- | --- | --- |
| Reference FASTA | `resources.reference` | Reference genome compatible with BAM alignments. |
| FASTA index | Derived from the FASTA path | Matching `.fai` file (e.g. `hg19.fa.fai`). |
| Sequence dictionary | Associated with the reference FASTA | Matching Picard/GATK `.dict` file (e.g. `hg19.dict`). |
| Target intervals | `resources.regions` | BED file with chromosome names and coordinates compatible with the reference. |
| VEP resources | `params.vep.resources` | Local VEP cache directory and any resources required for offline annotation. |

The FASTA index is an explicit input to DeepVariant. The sequence
dictionary is needed by GATK for conversion of target regions to a
Picard interval list. It must be associated with the same reference.
ASTRA does not automatically prepare these reference files.

A BED file is required by the current workflow for both variant calling
and hybrid-selection metrics.

## Assembly and cache

Set the VEP assembly and cache release in the configuration, for example:

```yaml
resources:
  reference: "/path/to/reference/hg19.fa"
  regions: "/path/to/reference/targets.bed"

params:
  deepVariant:
    model_type: "WES"
  vep:
    resources: "/path/to/vep_resources"
    reference_version: "hg19"
    cache_version: "109"
```

This excerpt includes the reference and tool settings; the full configuration
must additionally contain the three input-table paths. ASTRA accepts
`hg19`, `hg38`, `GRCh37` and `GRCh38` for the VEP assembly. The
workflow maps the UCSC assembly aliases to their Ensembl equivalents.
Ensure that the reference and cache are compatible, including chromosome
naming and assembly-specific sequences.

The current [VEP environment](../workflow/envs/vep.yaml) installs VEP
109.3. Use a release 109 cache for the selected assembly and species,
organized as expected by VEP inside the configured resources directory.
VEP runs offline with this cache.

Keep the reference files physically available for all jobs. For cluster runs,
use accessible shared paths. The ASTRA launcher binds the reference and
target BED parent directories and the VEP resources directory for container
execution.

## Reference organization

The [solida-core toolkit](https://github.com/solida-core/toolkit) includes
the [reference_organizer](https://github.com/solida-core/toolkit#reference_organizerpy)
utility for organizing reference files.

This is a separate utility, not a workflow rule. Verify that acquired
references, indexes, dictionaries and VEP resources match the versions
and paths required by your ASTRA configuration before starting a run.

See the [configuration guide](../config/README.md) for all parameters.
