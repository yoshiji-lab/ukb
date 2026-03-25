#!/usr/bin/env bash
set -euo pipefail

# Purpose:
#   Run local panel extraction across all requested panel x chromosome pairs.
#
# Usage:
#   bash scripts/03_run_all_panels.sh
#
# Optional:
#   export PANELS="01 02"
#   export CHRS="1 2 3"

PANELS="${PANELS:-$(seq -w 1 20)}"
CHRS="${CHRS:-$(seq 1 22)}"

for panel in ${PANELS}; do
  for chr in ${CHRS}; do
    echo "Running panel ${panel}, chr ${chr}"
    bash scripts/02_plink_extract_panel_chr.sh "${chr}" "${panel}"
  done
done
