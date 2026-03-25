#!/usr/bin/env bash
set -euo pipefail

# Purpose:
#   RAP version of the old plink extraction code, keeping the same logic:
#   - read chromosome-specific BGEN
#   - use common sample file
#   - keep one 50k panel
#   - make-bed
#   - exclude duplicate variant IDs from the MFI file
#
# Usage:
#   bash scripts/02_plink_extract_panel_chr.sh 1 01
#
# Arguments:
#   $1 = chromosome number (1..22)
#   $2 = panel number (01..20)

CHR="${1:?Provide chromosome number, e.g. 1}"
PANEL="${2:?Provide panel number, e.g. 01}"

PROJECT_ROOT_MNT="${PROJECT_ROOT_MNT:-/mnt/project/cy_analysis/ukb50k}"
ROOT="${ROOT:-${PROJECT_ROOT_MNT}/ldref_20x50k_white_british}"
THREADS="${THREADS:-8}"
MEM_MB="${MEM_MB:-40000}"

mkdir -p "${ROOT}/logs" "${ROOT}/tmp" "${ROOT}/bed/panel${PANEL}"

BGEN_DIR="${BGEN_DIR:-/mnt/project/Bulk/Imputation/UKB imputation from genotype}"
BGEN_FILE="${BGEN_FILE:-${BGEN_DIR}/ukb22828_c${CHR}_b0_v3.bgen}"
SAMPLE_FILE="${SAMPLE_FILE:-${BGEN_DIR}/ukb22828_c1_b0_v3.sample}"
MFI_FILE="${MFI_FILE:-${BGEN_DIR}/ukb_mfi_chr${CHR}_v3.txt}"

KEEP_FILE="${ROOT}/keep/rand.50k.panel${PANEL}.FID_IID.txt"
DUPS_FILE="${ROOT}/tmp/${CHR}.dups"
OUT_PREFIX="${ROOT}/bed/panel${PANEL}/chr${CHR}"

if ! command -v plink2 >/dev/null 2>&1; then
  echo "plink2 not found in PATH" >&2
  exit 1
fi

if [[ ! -f "${KEEP_FILE}" ]]; then
  echo "Missing keep file: ${KEEP_FILE}" >&2
  exit 1
fi

if [[ ! -f "${BGEN_FILE}" ]]; then
  echo "Missing BGEN file: ${BGEN_FILE}" >&2
  exit 1
fi

if [[ ! -f "${SAMPLE_FILE}" ]]; then
  echo "Missing sample file: ${SAMPLE_FILE}" >&2
  exit 1
fi

# Same duplicate-removal idea as the old code.
if [[ -f "${MFI_FILE}" ]]; then
  cut -f 2 "${MFI_FILE}" | sort | uniq -d > "${DUPS_FILE}"
else
  echo "Warning: MFI file not found, skipping duplicate-ID exclusion: ${MFI_FILE}" >&2
  : > "${DUPS_FILE}"
fi

plink2 \
  --bgen "${BGEN_FILE}" ref-first \
  --sample "${SAMPLE_FILE}" \
  --keep "${KEEP_FILE}" \
  --make-bed \
  --out "${OUT_PREFIX}" \
  --threads "${THREADS}" \
  --memory "${MEM_MB}" \
  --exclude "${DUPS_FILE}"
