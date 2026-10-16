#!/usr/bin/env bash
# Upload cache-prune RTL/collateral, then run only Xcelium and read-only audits.
# Genus is deliberately not launched by this script.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
remote="thangdtc.23ce@222.255.130.105"
remote_root="/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"

files=(
  h3_core/rtl/h3_soc_top.v
  h3_asic/scripts/run_genus_cache_prune.tcl
  h3_asic/scripts/run_xcelium_cache_prune.csh
  h3_asic/scripts/audit_sram_power_models.sh
  h3_asic/scripts/review_genus_run.sh
  h3_asic/scripts/run_joules_h3.csh
  h3_asic/scripts/run_joules_h3.tcl
  h3_asic/scripts/run_joules_cache_prune.csh
  h3_asic/scripts/deploy_cache_prune_candidate.sh
  h3_asic/reports/H3_RTL_CANDIDATE_CACHE_PRUNE_20261014.md
  h3_asic/PHASE_ARTIFACT_MANIFEST.md
  h3_asic/PHASE_RUN_LEDGER.md
)

# One authenticated upload instead of prompting once per directory.
tar -C "$root_dir" -czf - "${files[@]}" | \
  ssh "$remote" "mkdir -p '$remote_root' && tar -xzf - -C '$remote_root'"

ssh -t "$remote" "cd '$remote_root' && csh h3_asic/scripts/run_xcelium_cache_prune.csh && bash h3_asic/scripts/audit_sram_power_models.sh"
printf '%s\n' 'Upload/audit/Xcelium complete. Genus was NOT started.'
printf '%s\n' "Next user-run command on server: cd '$remote_root' && genus -f h3_asic/scripts/run_genus_cache_prune.tcl"
