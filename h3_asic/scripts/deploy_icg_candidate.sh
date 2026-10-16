#!/usr/bin/env bash
# Copy only the ICG experiment collateral to the existing server checkout.
# HOLD: run this only after the AON/clock-domain architecture review releases
# the inferred-ICG experiment.
# Run locally (WSL/Linux); SSH/rsync will prompt for the account password.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
REMOTE="thangdtc.23ce@222.255.130.105"
REMOTE_ROOT="/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"

ssh "$REMOTE" "mkdir -p '$REMOTE_ROOT/h3_asic/scripts' '$REMOTE_ROOT/h3_asic/reports'"
rsync -av \
  "$ROOT/h3_asic/scripts/run_genus.tcl" \
  "$ROOT/h3_asic/scripts/run_genus_icg_inferred.tcl" \
  "$ROOT/h3_asic/scripts/deploy_icg_candidate.sh" \
  "$REMOTE:$REMOTE_ROOT/h3_asic/scripts/"
rsync -av \
  "$ROOT/h3_asic/reports/H3_ICG_INFERENCE_PLAN_20261014.md" \
  "$REMOTE:$REMOTE_ROOT/h3_asic/reports/"
rsync -av \
  "$ROOT/h3_asic/PHASE_ARTIFACT_MANIFEST.md" \
  "$ROOT/h3_asic/PHASE_RUN_LEDGER.md" \
  "$ROOT/h3_asic/LOW_POWER_THROUGHPUT_IMPLEMENTATION_GUIDE.md" \
  "$REMOTE:$REMOTE_ROOT/h3_asic/"

printf '%s\n' 'Draft ICG collateral deployed. HOLD: do not run Genus until the AON architecture review is released.'
