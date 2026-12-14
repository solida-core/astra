# Pipeline usage

The recommended way to execute the current ASTRA development branch is
through the Makefile and its launcher.

## Quick navigation

- [Installation and Snakemake execution](astra_snakemake.md)
- [Workflow steps and dependency graph](astra_workflow.md)
- [User-provided files](user_files.md)
- [Reference resources](reference_files.md)
- [Detailed configuration](../config/README.md)

From the repository directory, after preparing the input files and
configuration:

```bash
make install
make dry-run w=analysis
make run w=analysis p="--cores 16"
```

For cluster execution, provide an appropriate Snakemake profile with
`P=/path/to/profile`.

After completion:

```bash
make report w=analysis
make rocrate w=analysis
```

For the complete set of launcher options, run `make help`. For report
configuration and the RO-Crate development status, see the
[main README](../README.md).

## SOLIDA integration

ASTRA belongs to the [solida-core](https://github.com/solida-core)
workflow collection. [SOLIDA](https://github.com/solida-core/solida)
provides a separate workflow management interface. Compatibility of the
current ASTRA development branch and its new launcher with that interface
has not been verified here; follow the Makefile procedure above for
the documented execution path.
