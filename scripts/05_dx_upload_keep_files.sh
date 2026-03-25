#!/usr/bin/env bash
set -euo pipefail

# Purpose:
#   Upload the 20 white-British LD reference keep-files into a RAP project.
#   Use this only when the keep-files are still on local disk and not already
#   present under /mnt/project in RAP.
#
# Usage:
#   export PROJECT="CERC_UKB_Nov042024"
#   export PROJECT_ROOT="/cy_analysis/ukb50k"
#   bash scripts/05_dx_upload_keep_files.sh
#
# Optional:
#   export PROJECT_KEEP_DIR="CERC_UKB_Nov042024:/cy_analysis/ukb50k/ldref_20x50k_white_british/keep"
#   export KEEP_GLOB="ldref_20x50k_white_british/keep/rand.50k.panel*.FID_IID.txt"

PROJECT="${PROJECT:-CERC_UKB_Nov042024}"
PROJECT_ROOT="${PROJECT_ROOT:-/cy_analysis/ukb50k}"
PROJECT_KEEP_DIR="${PROJECT_KEEP_DIR:-${PROJECT}:${PROJECT_ROOT}/ldref_20x50k_white_british/keep}"
PROJECT_KEEP_DIR="${PROJECT_KEEP_DIR%/}"
KEEP_GLOB="${KEEP_GLOB:-ldref_20x50k_white_british/keep/rand.50k.panel*.FID_IID.txt}"

if ! command -v dx >/dev/null 2>&1; then
  echo "dx CLI not found in PATH" >&2
  exit 1
fi

shopt -s nullglob
KEEP_FILES=( ${KEEP_GLOB} )
shopt -u nullglob

if [[ ${#KEEP_FILES[@]} -eq 0 ]]; then
  echo "No keep-files matched KEEP_GLOB=${KEEP_GLOB}" >&2
  exit 1
fi

for f in "${KEEP_FILES[@]}"; do
  echo "Uploading ${f} -> ${PROJECT_KEEP_DIR}/"
  dx upload "${f}" --destination "${PROJECT_KEEP_DIR}/"
done

echo
echo "Uploaded ${#KEEP_FILES[@]} keep-files to ${PROJECT_KEEP_DIR}/"
