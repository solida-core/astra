import errno
import pandas as pd
import os
import multiprocessing
import psutil
from snakemake.utils import validate

###############################################
# Validate config schema
###############################################
report: "../report/workflow.rst"

validate(config, schema="../schemas/config.schema.yaml")


###############################################
# Load input tables
###############################################
samples = pd.read_csv(config.get("samples"), sep='\t')
units = pd.read_csv(config.get("units"), sep='\t')
# A missing or null reheader disables the optional delivery stage.
REHEADER_ENABLED = config.get("reheader") is not None
reheader = None
if REHEADER_ENABLED:
    reheader = pd.read_csv(config["reheader"], sep='\t')
    if not {"LIMS", "Client"}.issubset(reheader.columns) or reheader.empty:
        raise ValueError("The reheader table must contain LIMS and Client columns and at least one mapping.")


###############################################
# Path resolvers
###############################################
def resolve_single_filepath(basepath, filename):
    return os.path.join(basepath, filename)


def resolve_results_filepath(dirname, filename):
    return os.path.join("results", dirname, filename)


def resolve_logs_filepath(dirname, filename):
    return os.path.join("logs", dirname, filename)


def resolve_benchmarks_filepath(dirname, filename):
    return os.path.join("benchmarks", dirname, filename)


def resolve_envs_filepath(filename):
    return os.path.join(workflow.basedir, "envs", filename)


def resolve_scripts_filepath(filename):
    return os.path.join(workflow.basedir, "scripts", filename)


###############################################
# Temporary path handling
###############################################
def temp_path(path=None):
    default_path = os.path.join("tmp")

    if path is None:
        os.makedirs(default_path, exist_ok=True)
        return os.path.abspath(default_path)

    try:
        os.makedirs(path, exist_ok=True)
        return os.path.abspath(path)
    except Exception:
        os.makedirs(default_path, exist_ok=True)
        return os.path.abspath(default_path)


###############################################
# BAM helpers
###############################################
def expand_filepath(filepath):
    filepath = os.path.expandvars(os.path.expanduser(filepath))
    if not os.path.isabs(filepath):
        raise FileNotFoundError(
            errno.ENOENT,
            os.strerror(errno.ENOENT) + " (path must be absolute)",
            filepath,
        )
    return filepath

def get_bams_by_sample(wildcards):
    return units.loc[units['sample'] == wildcards.sample, 'bam'].tolist()


###############################################
# VEP helpers
###############################################
def get_vep_genome_version(version=None):
    version = version if version else config.get("params").get("vep").get("reference_version")
    if version in ['hg19', 'hg38']:
        return 'GRCh37' if version in 'hg19' else 'GRCh38'
    return version


###############################################
# CPU helpers
###############################################
def cpu_count():
    return multiprocessing.cpu_count()

def conservative_cpu_count(reserve_cores=1, max_cores=8):
    cores = min(cpu_count(), max_cores)
    return max(cores - reserve_cores, 1)


###############################################
# Reheader helpers
###############################################
def get_sample_id(client_id):
    return reheader.loc[reheader['Client'] == client_id, 'LIMS'].item()

def get_filepath_by_client_id(wildcards, folder, pattern="samplename.ext"):
    sample_id = get_sample_id(wildcards.client)
    filepath = resolve_results_filepath(folder, pattern.replace("samplename", sample_id))
    return filepath
