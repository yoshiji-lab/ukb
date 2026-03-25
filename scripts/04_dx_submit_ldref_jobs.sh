#!/usr/bin/env bash
set -euo pipefail

# Purpose:
#   Submit 20 x 22 Swiss Army Knife jobs on UKB RAP
#   using the historical white-British LD-panel logic.
#
# Assumes:
#   1) You already created:
#        rand.50k.panel01.FID_IID.txt ... rand.50k.panel20.FID_IID.txt
#   2) Those files have been uploaded to a RAP project folder.
#   3) plink2 is available inside Swiss Army Knife in your RAP environment.
#
# Usage:
#   export PROJECT="CERC_UKB_Nov042024"
#   export PROJECT_ROOT="/cy_analysis/ukb50k"
#   bash scripts/04_dx_submit_ldref_jobs.sh
#
# Optional:
#   export APP="swiss-army-knife"
#   export KEEP_PROJECT_DIR="CERC_UKB_Nov042024:/cy_analysis/ukb50k/ldref_20x50k_white_british/keep"
#   export DEST_BASE="CERC_UKB_Nov042024:/cy_analysis/ukb50k/ldref_20x50k_white_british/bed"
#   export PRIORITY="normal"
#   export PANELS="01"
#   export CHRS="1"
#   export THREADS="8"
#   export MEM_MB="40000"
#   export BGEN_DIR="/mnt/project/Bulk/Imputation/UKB imputation from genotype"
#   export SAMPLE_FILE="/mnt/project/Bulk/Imputation/UKB imputation from genotype/ukb22828_c1_b0_v3.sample"

APP="${APP:-swiss-army-knife}"
PROJECT="${PROJECT:-CERC_UKB_Nov042024}"
PROJECT_ROOT="${PROJECT_ROOT:-/cy_analysis/ukb50k}"

KEEP_PROJECT_DIR="${KEEP_PROJECT_DIR:-${PROJECT}:${PROJECT_ROOT}/ldref_20x50k_white_british/keep}"
DEST_BASE="${DEST_BASE:-${PROJECT}:${PROJECT_ROOT}/ldref_20x50k_white_british/bed}"
KEEP_PROJECT_DIR="${KEEP_PROJECT_DIR%/}"
DEST_BASE="${DEST_BASE%/}"

THREADS="${THREADS:-8}"
MEM_MB="${MEM_MB:-40000}"
PRIORITY="${PRIORITY:-normal}"
INSTANCE_TYPE="${INSTANCE_TYPE:-}"
PANELS="${PANELS:-$(seq -w 1 20)}"
CHRS="${CHRS:-$(seq 1 22)}"

# Edit these if your RAP Bulk paths differ.
BGEN_DIR="${BGEN_DIR:-/mnt/project/Bulk/Imputation/UKB imputation from genotype}"
SAMPLE_FILE="${SAMPLE_FILE:-${BGEN_DIR}/ukb22828_c1_b0_v3.sample}"

if ! command -v dx >/dev/null 2>&1; then
  echo "dx CLI not found in PATH" >&2
  exit 1
fi

mkdir -p submit_logs
printf "job_id\tpanel\tchr\tjob_name\n" > submit_logs/ldref_jobs.tsv

for panel in ${PANELS}; do
  KEEP_INPUT="${KEEP_PROJECT_DIR}/rand.50k.panel${panel}.FID_IID.txt"

  for chr in ${CHRS}; do
    JOB_NAME="ldref_wb_panel${panel}_chr${chr}"

    CMD=$(cat <<EOF
set -euo pipefail

CHR=${chr}
PANEL=${panel}
THREADS=${THREADS}
MEM_MB=${MEM_MB}

BGEN_DIR="${BGEN_DIR}"
BGEN_FILE="\${BGEN_DIR}/ukb22828_c\${CHR}_b0_v3.bgen"
SAMPLE_FILE="${SAMPLE_FILE}"
MFI_FILE="\${BGEN_DIR}/ukb_mfi_chr\${CHR}_v3.txt"
KEEP_FILE="rand.50k.panel${panel}.FID_IID.txt"

echo "Running panel \${PANEL}, chr \${CHR}"
echo "BGEN_FILE=\${BGEN_FILE}"
echo "SAMPLE_FILE=\${SAMPLE_FILE}"
echo "MFI_FILE=\${MFI_FILE}"
echo "KEEP_FILE=\${KEEP_FILE}"

[[ -f "\${BGEN_FILE}" ]] || { echo "Missing BGEN: \${BGEN_FILE}" >&2; exit 1; }
[[ -f "\${SAMPLE_FILE}" ]] || { echo "Missing SAMPLE: \${SAMPLE_FILE}" >&2; exit 1; }
[[ -f "\${MFI_FILE}" ]] || { echo "Missing MFI: \${MFI_FILE}" >&2; exit 1; }
[[ -f "\${KEEP_FILE}" ]] || { echo "Missing KEEP file in job workspace: \${KEEP_FILE}" >&2; exit 1; }

# Same duplicate-variant-ID logic as the old code.
cut -f 2 "\${MFI_FILE}" | sort | uniq -d > "\${CHR}.dups"

plink2 \\
  --bgen "\${BGEN_FILE}" ref-first \\
  --sample "\${SAMPLE_FILE}" \\
  --keep "\${KEEP_FILE}" \\
  --make-bed \\
  --out "panel${panel}.chr\${CHR}" \\
  --threads "\${THREADS}" \\
  --memory "\${MEM_MB}" \\
  --exclude "\${CHR}.dups"

# Keep output folder clean: only upload the LD panel files.
rm -f "\${CHR}.dups"

ls -lh panel${panel}.chr\${CHR}.bed panel${panel}.chr\${CHR}.bim panel${panel}.chr\${CHR}.fam
EOF
)

    RUN_CMD=(
      dx run "${APP}"
      -iin="${KEEP_INPUT}"
      -icmd="${CMD}"
      --name "${JOB_NAME}"
      --destination "${DEST_BASE}/panel${panel}/"
      --priority "${PRIORITY}"
      --brief
      -y
    )

    if [[ -n "${INSTANCE_TYPE}" ]]; then
      RUN_CMD+=( --instance-type "${INSTANCE_TYPE}" )
    fi

    JOB_ID="$("${RUN_CMD[@]}")"

    printf "%s\t%s\t%s\t%s\n" "${JOB_ID}" "${panel}" "${chr}" "${JOB_NAME}" \
      | tee -a submit_logs/ldref_jobs.tsv
  done
done

echo
echo "Submitted all jobs."
echo "Job table: submit_logs/ldref_jobs.tsv"
