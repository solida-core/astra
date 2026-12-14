# User files

ASTRA requires pre-aligned BAM files, reference resources, a YAML
configuration and two TSV tables. The reheader table is optional. It does not perform alignment, duplicate marking
or recalibration of reads; prepare suitable aligned BAMs upstream.

## Configuration and sample tables

| File | Required fields or purpose |
| --- | --- |
| [config.yaml](../config/config.yaml) | Input table paths, reference resources and tool parameters. |
| [samples.tsv](../config/samples.tsv) | `sample`, `units`: sample identifiers and their associated sequencing units. |
| [units.tsv](../config/units.tsv) | `sample`, `unit`, `bam`: one record per technical unit, with the path to its input BAM. |
| [reheader.tsv](../config/reheader.tsv) (optional) | `LIMS`, `Client`: mapping of internal identifiers to delivery identifiers. |

Use actual tab characters as separators, preserve the exact column names,
and provide one or more data rows in each table. Unit identifiers and
sample identifiers must be consistent between the required tables and,
when delivery is enabled, the reheader table. If delivery is needed without
renaming, map each LIMS identifier to itself.

Input BAM paths should be absolute, and BAMs should be coordinate-sorted
and aligned against the same reference. The current units table requires
the column `bam`, not `bam_path`.

The paths to the required tables and optional reheader are declared in the
main configuration:

```yaml
samples: config/samples.tsv
units: config/units.tsv
reheader: config/reheader.tsv
```

To disable delivery, use `reheader: null` or omit the key altogether.
In this mode, no reheader table is required. Results retain the original
sample identifiers.

Relative paths are resolved against the run directory. Keep a project-specific
YAML and its tables together in a directory named `config/` to archive the
configuration when the launcher creates a run. External absolute paths may
also be used, but referenced files are not automatically copied into the
archive.

See the [configuration guide](../config/README.md) for the complete
configuration, consistent example tables and run-directory behavior,
and [reference files](reference_files.md) for the resource requirements.
