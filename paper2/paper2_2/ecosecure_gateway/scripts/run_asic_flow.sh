#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
export H3_ASIC_ENV="${H3_ASIC_ENV:-$ROOT/h3_asic/config/h3_asic.env}"
source "$H3_ASIC_ENV"
bash "$ROOT/h3_asic/scripts/check_inputs.sh"
echo "[INFO] Run Genus with: genus -batch -files $ROOT/h3_asic/scripts/run_genus.tcl"
echo "[INFO] Innovus/Voltus scripts will be enabled after technology-specific setup is supplied."
