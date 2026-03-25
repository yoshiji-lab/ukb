#!/usr/bin/env bash
set -euo pipefail

# Purpose:
#   Reproduce the old LD-panel logic as closely as possible:
#   - use the historical white-British subset
#   - intersect with the imputed sample file
#   - generate 20 reproducible 50k panels
#
# Usage:
#   bash scripts/01_make_20_white_british_panels.sh
#
# Notes:
#   - The default RAP text-file location below comes from your older
#     Swiss Army Knife setup under /cy_analysis/ukb50k.
#   - This preserves the old "white British" logic rather than broad EUR ancestry.

PROJECT_ROOT_MNT="${PROJECT_ROOT_MNT:-/mnt/project/cy_analysis/ukb50k}"
OUTDIR="${OUTDIR:-${PROJECT_ROOT_MNT}/ldref_20x50k_white_british}"
NPANELS="${NPANELS:-20}"
PANEL_SIZE="${PANEL_SIZE:-50000}"
BASE_SEED="${BASE_SEED:-20260325}"

mkdir -p "${OUTDIR}" "${OUTDIR}/keep" "${OUTDIR}/tmp" "${OUTDIR}/logs"

# Historical sample QC text file equivalent to old ukb24268_sqc_v2.txt.
# Older RAP jobs stored text inputs under /cy_analysis/ukb50k, which is
# exposed inside RAP workspaces as /mnt/project/cy_analysis/ukb50k.
RAP_TEXT_DIR="${RAP_TEXT_DIR:-${PROJECT_ROOT_MNT}}"
SQC_FILE="${SQC_FILE:-${RAP_TEXT_DIR}/ukb24268_sqc_v2.txt}"

# RAP bulk imputation sample file.
SAMPLE_FILE="${SAMPLE_FILE:-/mnt/project/Bulk/Imputation/UKB imputation from genotype/ukb22828_c1_b0_v3.sample}"

if [[ ! -f "${SQC_FILE}" ]]; then
  echo "Missing SQC file: ${SQC_FILE}" >&2
  exit 1
fi

if [[ ! -f "${SAMPLE_FILE}" ]]; then
  echo "Missing sample file: ${SAMPLE_FILE}" >&2
  exit 1
fi

if ! command -v python3 >/dev/null 2>&1; then
  echo "python3 not found in PATH" >&2
  exit 1
fi

WHITE_BRITISH_FILE="${OUTDIR}/in.white.British.ancestry.subset.txt"
ELIGIBLE_FILE="${OUTDIR}/in.white.British.ancestry.subset.imputed.txt"

# Column 23 == 1 means the participant is in the historical white-British subset.
awk '$23==1 { print $1, $1 }' "${SQC_FILE}" > "${WHITE_BRITISH_FILE}"

awk 'FNR==NR { m[$1]=$1; next } $1 in m { print $1, $1 }' \
  "${WHITE_BRITISH_FILE}" \
  "${SAMPLE_FILE}" \
  > "${ELIGIBLE_FILE}"

python3 - "${ELIGIBLE_FILE}" \
           "${OUTDIR}/keep" \
           "${NPANELS}" \
           "${PANEL_SIZE}" \
           "${BASE_SEED}" <<'PY'
import random
import sys
from pathlib import Path

eligible = Path(sys.argv[1])
keep_dir = Path(sys.argv[2])
npanels = int(sys.argv[3])
panel_size = int(sys.argv[4])
base_seed = int(sys.argv[5])

ids = []
with eligible.open() as f:
    for line in f:
        line = line.strip()
        if not line:
            continue
        ids.append(line)

n = len(ids)
if panel_size > n:
    raise SystemExit(f"PANEL_SIZE={panel_size} exceeds eligible n={n}")

for i in range(1, npanels + 1):
    rng = random.Random(base_seed + i)
    sampled = rng.sample(ids, panel_size)
    out = keep_dir / f"rand.50k.panel{i:02d}.FID_IID.txt"
    with out.open("w") as fh:
        fh.write("\n".join(sampled) + "\n")

print(f"Wrote {npanels} panels of size {panel_size} from n={n} eligible IDs")
PY
