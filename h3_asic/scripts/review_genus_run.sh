#!/usr/bin/env bash
# Materialize a readable Phase-3/4 evidence record from one completed Genus run.
# This script refuses incomplete runs; it never labels timing clean based only on
# a missing report.
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <h3_asic/work/runs/run-id>" >&2
    exit 64
fi

run_dir=$(cd "$1" && pwd)
reports="$run_dir/reports"
[[ -d "$reports" ]] || reports="$run_dir/reports_synth"
required=(RUN_PROVENANCE.txt timing.rpt final_constraints.rpt area.rpt timing_lint.rpt gates.rpt power.rpt)
for report in "${required[@]}"; do
    [[ -s "$run_dir/$report" || -s "$reports/$report" ]] || {
        echo "ERROR: incomplete Genus run; missing $report" >&2
        exit 65
    }
done

qor="$reports/final_qor.rpt"
[[ -s "$qor" ]] || qor="$reports/qor.rpt"
[[ -s "$qor" ]] || { echo "ERROR: incomplete Genus run; missing final_qor.rpt or qor.rpt" >&2; exit 65; }
constraints="$reports/final_constraints.rpt"
lint="$reports/timing_lint.rpt"
netlist="$run_dir/outputs_synth/h3_soc_top.vg"
[[ -s "$netlist" ]] || { echo "ERROR: incomplete Genus run; missing macro-mapped netlist $netlist" >&2; exit 65; }
out="$run_dir/PHASE3_4_REVIEW.md"

{
    echo '# Phase 3/4 Genus Review'
    echo
    echo "- Run directory: \`$run_dir\`"
    echo '- Scope: pre-layout synthesis only; no placement, CTS, routed parasitics, or signoff power claim.'
    echo '- Status: evidence extracted automatically; engineering disposition is recorded below.'
    echo
    echo '## Provenance'
    echo
    echo '```text'
    cat "$run_dir/RUN_PROVENANCE.txt"
    echo '```'
    echo
    echo '## Final QoR'
    echo
    echo '```text'
    awk '/^Timing$/ {show=1} show {print} /^Hostname[[:space:]]/ {exit}' "$qor"
    echo '```'
    echo
    echo '## Constraint review'
    echo
    echo '```text'
    cat "$constraints"
    echo '```'
    echo
    echo '## Timing-lint review'
    echo
    echo '```text'
    cat "$lint"
    echo '```'
    echo
    echo '## Evidence integrity'
    echo
    echo '```text'
    sha256sum "$run_dir/RUN_PROVENANCE.txt" "$qor" "$reports/timing.rpt" \
        "$constraints" "$reports/area.rpt" "$reports/gates.rpt" "$reports/power.rpt" "$lint"
    echo '```'
    echo
    echo '## Macro evidence in final netlist'
    echo
    echo '```text'
    for cell in MEM1_256X32 MEM2_512X32 MEM2_1024X32 MEM2_4096X32; do
        count=$(grep -Ec "^[[:space:]]*$cell[[:space:]]" "$netlist" || true)
        printf '%-16s %s instance declarations\n' "$cell" "$count"
    done
    echo '```'
    echo
    echo '## Disposition'
    echo
    if grep -q '^pvt=' "$run_dir/RUN_PROVENANCE.txt"; then
        echo '- **Metadata warning:** this run uses the retired single-PVT provenance format. It may be retained as an exploratory baseline, but it cannot close Phase 3/4; rerun with explicit max/min Liberty conditions.'
    else
        echo '- Provenance format includes explicit max/min Liberty conditions.'
    fi
    echo '- Record setup/hold/TNS/WNS only from the Final QoR and timing reports above.'
    echo '- Resolve every reported violation or document a reviewed waiver before calling Phase 4 closed.'
    echo '- This run is not a macro-mapped or post-route PPA result unless its provenance explicitly says so.'
} > "$out"

echo "[PASS] wrote $out"
