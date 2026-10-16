#!/usr/bin/env bash
# Queue exactly one clean Genus rerun after an existing exploratory PID exits.
# It does not signal, stop, or otherwise modify the predecessor process.
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <predecessor-genus-pid>" >&2
    exit 64
fi

predecessor_pid=$1
project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
cd "$project_root"

while kill -0 "$predecessor_pid" 2>/dev/null; do
    sleep 30
done

run_id="phase3_genus_clean_$(date +%Y%m%d_%H%M%S)"
export H3_RUN_ID="$run_id"
echo "[INFO] predecessor $predecessor_pid exited; starting $run_id"

if csh -f h3_asic/scripts/run_genus_vku45.csh; then
    h3_asic/scripts/review_genus_run.sh "h3_asic/work/runs/$run_id"
    echo "[PASS] clean Genus run and review complete: $run_id"
else
    echo "[FAIL] clean Genus launcher failed: $run_id" >&2
    exit 1
fi
