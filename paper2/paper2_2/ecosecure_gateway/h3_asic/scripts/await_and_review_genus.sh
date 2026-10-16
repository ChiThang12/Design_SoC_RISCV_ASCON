#!/usr/bin/env bash
# Wait for an existing Genus PID, then materialize either its Phase-3/4 review
# or an explicit incomplete-run record.  This script never launches or stops
# Genus itself.
set -euo pipefail

if [[ $# -ne 2 ]]; then
    echo "usage: $0 <genus-pid> <run-directory>" >&2
    exit 64
fi

pid=$1
run_dir=$(cd "$2" && pwd)
project_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
console_log="$project_root/h3_asic/work/$(basename "$run_dir").genus.console.log"

while kill -0 "$pid" 2>/dev/null; do
    sleep 30
done

if "$project_root/h3_asic/scripts/review_genus_run.sh" "$run_dir"; then
    echo "[PASS] completed review for $(basename "$run_dir")"
    exit 0
fi

failure="$run_dir/PHASE3_4_REVIEW_FAILED.md"
{
    echo '# Phase 3/4 Genus Review — Incomplete Run'
    echo
    echo "- Run directory: \`$run_dir\`"
    echo "- Observed Genus PID: \`$pid\`"
    echo '- The process ended before the required report set was available.'
    echo
    echo '## Console tail'
    echo
    echo '```text'
    if [[ -f "$console_log" ]]; then
        tail -200 "$console_log"
    else
        echo "Console log not found: $console_log"
    fi
    echo '```'
} > "$failure"
echo "[FAIL] wrote $failure" >&2
exit 1
