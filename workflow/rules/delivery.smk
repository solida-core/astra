###############################################
# Delivery helpers
###############################################
def delivery_sed_replacement(value):
    # Escape the replacement part of a GNU sed substitution.
    return str(value).replace("\\", "\\\\").replace("&", "\\&").replace("/", "\\/")


def delivery_sed_expression(wildcards):
    # Treat the LIMS identifier as a literal, not a regular expression.
    sample_id = str(get_sample_id(wildcards.client))
    if not sample_id:
        raise ValueError("Empty LIMS identifier")
    pattern = "".join("\\" + char if char in r"\.^$*[/" else char for char in sample_id)
    return "s/" + pattern + "/" + delivery_sed_replacement(wildcards.client) + "/g"


def delivery_bam_sed_expression(wildcards):
    return r"/^@RG\t/s/\tSM:[^\t]*/\tSM:" + delivery_sed_replacement(wildcards.client) + "/g"


rule delivery_bam:
    """
    Replace BAM read-group sample identifiers and index the delivered BAM.
    """
    input:
        bam = lambda wildcards: get_filepath_by_client_id(
            wildcards, folder="reads", pattern="samplename.bam"
        ),
        mapping = config["reheader"],
    output:
        bam = resolve_results_filepath("delivery", "{client}/{client}.bam"),
        bai = resolve_results_filepath("delivery", "{client}/{client}.bam.bai"),
    params:
        expression = delivery_bam_sed_expression,
    conda:
        resolve_envs_filepath("samtools.yaml")
    log:
        resolve_logs_filepath("delivery_bam", "{client}.log")
    benchmark:
        resolve_benchmarks_filepath("delivery_bam", "{client}.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    resources:
        tmpdir = temp_path(),
    shell:
        r"""
        (
            set -euo pipefail
            samtools view -H {input.bam:q} |
                sed {params.expression:q} |
                samtools reheader - {input.bam:q} > {output.bam:q}
            samtools index -@ $(({threads} - 1)) {output.bam:q} {output.bai:q}
        ) > {log:q} 2>&1
        """


rule delivery_calling:
    """
    Replace identifiers in the variant-call VCF header and index the VCF.
    """
    input:
        vcf = lambda wildcards: get_filepath_by_client_id(
            wildcards, folder="calling", pattern="samplename/samplename.vcf.gz"
        ),
        mapping = config["reheader"],
    output:
        vcf = resolve_results_filepath("delivery", "{client}/{client}.vcf.gz"),
        tbi = resolve_results_filepath("delivery", "{client}/{client}.vcf.gz.tbi"),
    params:
        expression = delivery_sed_expression,
    conda:
        resolve_envs_filepath("samtools.yaml")
    log:
        resolve_logs_filepath("delivery_calling", "{client}.log")
    benchmark:
        resolve_benchmarks_filepath("delivery_calling", "{client}.txt")
    threads: 1
    resources:
        tmpdir = temp_path(),
    shell:
        r"""
        (
            set -euo pipefail
            header=$(mktemp -- {resources.tmpdir:q}/delivery-calling.XXXXXXXX)
            trap 'rm -f -- "$header"' EXIT
            bcftools view -h {input.vcf:q} |
                sed {params.expression:q} > "$header"
            bcftools reheader -h "$header" -o {output.vcf:q} {input.vcf:q}
            tabix -f -p vcf {output.vcf:q}
        ) > {log:q} 2>&1
        """


rule delivery_annotation:
    """
    Prepare the delivered annotated VCF, its index, and the annotated TSV.
    """
    input:
        vcf = lambda wildcards: get_filepath_by_client_id(
            wildcards, folder="annotation", pattern="samplename/samplename.annotated.vcf"
        ),
        tsv = lambda wildcards: get_filepath_by_client_id(
            wildcards, folder="annotation", pattern="samplename/samplename.annotated.tsv"
        ),
        mapping = config["reheader"],
    output:
        vcf = temp(resolve_results_filepath("delivery", "{client}/{client}.annotated.vcf")),
        tsv = resolve_results_filepath("delivery", "{client}/{client}.annotated.tsv"),
        gz = resolve_results_filepath("delivery", "{client}/{client}.annotated.vcf.gz"),
        tbi = resolve_results_filepath("delivery", "{client}/{client}.annotated.vcf.gz.tbi"),
    params:
        expression = delivery_sed_expression,
    conda:
        resolve_envs_filepath("samtools.yaml")
    log:
        resolve_logs_filepath("delivery_annotated", "{client}.log")
    benchmark:
        resolve_benchmarks_filepath("delivery_annotated", "{client}.txt")
    threads:
        conservative_cpu_count(reserve_cores=2, max_cores=99)
    resources:
        tmpdir = temp_path(),
    shell:
        r"""
        (
            set -euo pipefail
            header=$(mktemp -- {resources.tmpdir:q}/delivery-annotated.XXXXXXXX)
            trap 'rm -f -- "$header"' EXIT
            bcftools view -h {input.vcf:q} |
                sed {params.expression:q} > "$header"
            bcftools reheader -h "$header" -o {output.vcf:q} {input.vcf:q}
            bgzip -@ {threads} -c {output.vcf:q} > {output.gz:q}
            tabix -f -p vcf {output.gz:q}
            sed {params.expression:q} {input.tsv:q} > {output.tsv:q}
        ) > {log:q} 2>&1
        """


rule delivery_metrics:
    """
    Copy hybrid-selection metrics to the client delivery directory.
    """
    input:
        dat = lambda wildcards: get_filepath_by_client_id(
            wildcards, folder="metrics", pattern="samplename.hsmetrics.dat"
        ),
        mapping = config["reheader"],
    output:
        dat = resolve_results_filepath("delivery", "{client}/{client}.hsmetrics.dat"),
    conda:
        resolve_envs_filepath("rsync.yaml")
    log:
        resolve_logs_filepath("delivery_metrics", "{client}.log")
    benchmark:
        resolve_benchmarks_filepath("delivery_metrics", "{client}.txt")
    threads: 1
    resources:
        tmpdir = temp_path(),
    shell:
        "rsync -az -- {input.dat:q} {output.dat:q} > {log:q} 2>&1"
