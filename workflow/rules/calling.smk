rule call_variants:
    """
    Call variants with DeepVariant from the preprocessed BAM.
    """
    input:
        bam = rules.preprocessing.output.bam,
        bai = rules.preprocessing.output.bai,
        genome = config["resources"]["reference"],
        fai = config["resources"]["reference"] + ".fai",
        regions = config["resources"]["regions"],
    output:
        vcf = resolve_results_filepath("calling", "{sample}/{sample}.vcf.gz"),
    params:
        type = config["params"]["deepVariant"]["model_type"],
        outdir = resolve_results_filepath("calling", "{sample}"),
    singularity:
        "docker://google/deepvariant:1.6.1"
    log:
        resolve_logs_filepath("calling", "{sample}.log")
    benchmark:
        resolve_benchmarks_filepath("calling", "{sample}.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    resources:
        tmpdir = temp_path(),
    localrule: True
    shell:
        "/opt/deepvariant/bin/run_deepvariant "
        "--model_type={params.type:q} "
        "--ref={input.genome:q} "
        "--reads={input.bam:q} "
        "--regions {input.regions:q} "
        "--output_vcf={output.vcf:q} "
        "--intermediate_results_dir {params.outdir:q} "
        "--num_shards={threads} "
        "> {log:q} 2>&1"
