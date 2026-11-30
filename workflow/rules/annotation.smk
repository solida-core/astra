rule vep2vcf:
    """
    Annotate called variants with VEP in VCF format.
    """
    input:
        vcf = rules.call_variants.output.vcf,
        vep_resources = config["params"]["vep"]["resources"],
    output:
        vcf = resolve_results_filepath("annotation", "{sample}/{sample}.annotated.vcf"),
    params:
        genome_version = get_vep_genome_version(),
        cache_version = config["params"]["vep"]["cache_version"],
    conda:
        resolve_envs_filepath("vep.yaml")
    log:
        resolve_logs_filepath("annotation", "{sample}.vcf.log")
    benchmark:
        resolve_benchmarks_filepath("annotation", "{sample}.vcf.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    resources:
        tmpdir = temp_path(),
    shell:
        "vep "
        "--input_file {input.vcf:q} "
        "--output_file {output.vcf:q} "
        "--dir {input.vep_resources:q} "
        "--assembly {params.genome_version:q} "
        "--cache --cache_version {params.cache_version:q} "
        "--offline --everything "
        "--fork {threads} "
        "--vcf "
        "> {log:q} 2>&1"


rule vep2tsv:
    """
    Annotate called variants with VEP in tabular format.
    """
    input:
        vcf = rules.call_variants.output.vcf,
        vep_resources = config["params"]["vep"]["resources"],
    output:
        tsv = resolve_results_filepath("annotation", "{sample}/{sample}.annotated.tsv"),
    params:
        genome_version = get_vep_genome_version(),
        cache_version = config["params"]["vep"]["cache_version"],
    conda:
        resolve_envs_filepath("vep.yaml")
    log:
        resolve_logs_filepath("annotation", "{sample}.tsv.log")
    benchmark:
        resolve_benchmarks_filepath("annotation", "{sample}.tsv.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    resources:
        tmpdir = temp_path(),
    shell:
        "vep "
        "--input_file {input.vcf:q} "
        "--output_file {output.tsv:q} "
        "--dir {input.vep_resources:q} "
        "--assembly {params.genome_version:q} "
        "--cache --cache_version {params.cache_version:q} "
        "--offline --everything "
        "--fork {threads} "
        "--tab "
        "> {log:q} 2>&1"
