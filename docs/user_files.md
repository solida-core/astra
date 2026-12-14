# User files

ASTRA requires pre-aligned BAM files, reference resources and four
configuration files. It does not perform alignment, duplicate marking
or recalibration of reads; prepare suitable aligned BAMs upstream.

## Configuration and sample tables

| File | Required fields or purpose |
| --- | --- |
| [config.yaml](../config/config.yaml) | Input table paths, reference resources and tool parameters. |
| [samples.tsv](../config/samples.tsv) | `sample`, `units`: sample identifiers and their associated sequencing units. |
| [units.tsv](../config/units.tsv) | `sample`, `unit`, `bam`: one record per technical unit, with the path to its input BAM. |
| [reheader.tsv](../config/reheader.tsv) | `LIMS`, `Client`: mapping of internal identifiers to delivery identifiers. |

Use actual tab characters as separators, preserve the exact column names,
and provide one or more data rows in each table. Unit identifiers and
sample mappings must be consistent across the three files. The reheader
table is required; if sample names are to remain unchanged, map each LIMS
identifier to itself.

Input BAM paths should be absolute, and BAMs should be coordinate-sorted
and aligned against the same reference. The current units table requires
the column `bam`, not `bam_path`.

The paths to the three tables are declared in the main configuration:

```yaml
samples: config/samples.tsv
units: config/units.tsv
reheader: config/reheader.tsv
```

Relative paths are resolved against the run directory. Keep a project-specific
YAML and its tables together in a directory named `config/` to archive all
four files when the launcher creates a run. External absolute paths may
also be used, but referenced files are not automatically copied into the
archive.

See the [configuration guide](../config/README.md) for the complete
configuration, consistent example tables and run-directory behavior,
and [reference files](reference_files.md) for the resource requirements.
