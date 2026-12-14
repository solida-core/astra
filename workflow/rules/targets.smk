def preprocessing_targets():
    return [
        expand(
            resolve_results_filepath("reads", "{sample}.bam"),
            sample=samples['sample'],
        ),
        expand(
            resolve_results_filepath("reads", "{sample}.bam.bai"),
            sample=samples['sample'],
        ),
    ]


def metrics_targets():
    return [
        expand(
            resolve_results_filepath("metrics", "{sample}.hsmetrics.dat"),
            sample=samples['sample'],
        ),
    ]


def calling_targets():
    return [
        expand(
            resolve_results_filepath("calling", "{sample}/{sample}.vcf.gz"),
            sample=samples['sample'],
        ),
    ]


def annotation_targets():
    return [
        expand(
            resolve_results_filepath("annotation", "{sample}/{sample}.annotated.vcf"),
            sample=samples['sample'],
        ),
        expand(
            resolve_results_filepath("annotation", "{sample}/{sample}.annotated.tsv"),
            sample=samples['sample'],
        ),
    ]


def delivery_targets():
    if not REHEADER_ENABLED:
        return []
    return [
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.bam"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.bam.bai"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.vcf.gz"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.vcf.gz.tbi"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.annotated.vcf.gz"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.annotated.vcf.gz.tbi"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.annotated.tsv"),
            client=reheader['Client'],
        ),
        expand(
            resolve_results_filepath("delivery", "{client}/{client}.hsmetrics.dat"),
            client=reheader['Client'],
        ),
    ]
