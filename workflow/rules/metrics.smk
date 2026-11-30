rule BedToIntervalList:
    """
    Convert BED regions to a Picard interval list.
    """
    input:
        bed = config.get("resources").get("regions"),
        genome = config.get("resources").get("reference"),
    output:
        ilist = resolve_results_filepath(
            "metrics", "regions.interval_list"
        ),
    log:
        resolve_logs_filepath("metrics", "bed2IntervalList.log")
    benchmark:
        resolve_benchmarks_filepath("metrics", "bed2IntervalList.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    conda:
        resolve_envs_filepath("gatk.yaml")
    resources:
        tmpdir = temp_path(),
    shell:
        "gatk BedToIntervalList "
        "--INPUT {input.bed:q} "
        "--SEQUENCE_DICTIONARY {input.genome:q} "
        "--OUTPUT {output.ilist:q} "
        "> {log:q} 2>&1"


rule CollectHsMetrics:
    """
    Collect hybrid-selection metrics for each sample.
    """
    input:
        bam = rules.preprocessing.output.bam,
        bai = rules.preprocessing.output.bai,
        ilist = rules.BedToIntervalList.output.ilist,
    output:
        metrics = resolve_results_filepath(
            "metrics", "{sample}.hsmetrics.dat"
        ),
    log:
        resolve_logs_filepath(
            "metrics", "{sample}.CollectHsMetrics.log"
        )
    benchmark:
        resolve_benchmarks_filepath(
            "metrics", "{sample}.CollectHsMetrics.txt"
        )
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    conda:
        resolve_envs_filepath("gatk.yaml")
    resources:
        tmpdir = temp_path(),
    shell:
        "gatk CollectHsMetrics "
        "--BAIT_INTERVALS {input.ilist:q} "
        "--TARGET_INTERVALS {input.ilist:q} "
        "--INPUT {input.bam:q} "
        "--OUTPUT {output.metrics:q} "
        "> {log:q} 2>&1"
