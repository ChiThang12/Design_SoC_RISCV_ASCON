#!/usr/bin/env bash
# Read-only Phase-1 audit: prove that every macro used by the H3 wrappers has
# max/min Liberty and LEF collateral whose logical/macro names agree.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pdk_root="${H3_PDK_ROOT:-/home/thangdtc.23ce/synthesis_cnx_vku/LIBS}"
out_file="${1:-$root_dir/h3_asic/reports/H3_SRAM_COLLATERAL_AUDIT_$(date +%Y%m%d).md}"
mkdir -p "$(dirname "$out_file")"

macros=(MEM1_256X32 MEM2_512X32 MEM2_1024X32 MEM2_4096X32)
status=0
if command -v rg >/dev/null 2>&1; then
    text_has() { rg -q "$1" "$2"; }
else
    text_has() { grep -Eq "$1" "$2"; }
fi
{
    echo "# H3 SRAM collateral audit"
    echo
    echo "- UTC: $(date -u +%FT%TZ)"
    echo "- PDK root: \`$pdk_root\`"
    echo
    echo "| Macro | max Liberty | min Liberty | LEF | logical cell | LEF macro | Result |"
    echo "| --- | --- | --- | --- | --- | --- | --- |"
    for macro in "${macros[@]}"; do
        max="$pdk_root/lib/max/${macro}_slow.lib"
        min="$pdk_root/lib/min/${macro}_slow.lib"
        lef="$pdk_root/lef/${macro}.lef"
        max_ok=no; min_ok=no; lef_ok=no; cell_ok=no; macro_ok=no
        [[ -s "$max" ]] && max_ok=yes
        [[ -s "$min" ]] && min_ok=yes
        [[ -s "$lef" ]] && lef_ok=yes
        if [[ $max_ok == yes && $min_ok == yes ]] && \
           text_has "cell[[:space:]]*\([[:space:]]*$macro[[:space:]]*\)" "$max" && \
           text_has "cell[[:space:]]*\([[:space:]]*$macro[[:space:]]*\)" "$min"; then
            cell_ok=yes
        fi
        if [[ $lef_ok == yes ]] && text_has "^[[:space:]]*MACRO[[:space:]]+$macro([[:space:]]|$)" "$lef"; then
            macro_ok=yes
        fi
        result=PASS
        if [[ $max_ok != yes || $min_ok != yes || $lef_ok != yes || $cell_ok != yes || $macro_ok != yes ]]; then
            result=FAIL
            status=1
        fi
        echo "| \`$macro\` | $max_ok | $min_ok | $lef_ok | $cell_ok | $macro_ok | **$result** |"
    done
    echo
    echo "The audit establishes file/name consistency only. Pin timing, power arcs,"
    echo "LEF geometry and post-route extraction remain separate Phase-1/5B checks."
} > "$out_file"

cat "$out_file"
exit "$status"
