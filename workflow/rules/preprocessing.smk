rule preprocessing:
    """
    Merge BAM files belonging to the same sample and index the merged BAM.
    """
    input:
        bams = lambda wildcards: get_bams_by_sample(wildcards)
    output:
        bam = resolve_results_filepath("reads", "{sample}.bam"),
        bai = resolve_results_filepath("reads", "{sample}.bam.bai")
    log:
        resolve_logs_filepath("merge", "{sample}.log")
    benchmark:
        resolve_benchmarks_filepath("merge", "{sample}.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    conda:
        resolve_envs_filepath("samtools.yaml")
    resources:
        tmpdir = temp_path()
    shell:
        "( "
        "samtools merge {output.bam:q} {input.bams:q} && "
        "samtools index {output.bam:q} {output.bai:q} "
        ") > {log:q} 2>&1"

