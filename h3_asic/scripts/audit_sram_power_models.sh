#!/usr/bin/env bash
# Read-only audit for suspicious SRAM Liberty power data and max/min identity.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pdk_root="${H3_PDK_ROOT:-/home/thangdtc.23ce/synthesis_cnx_vku/LIBS}"
out_file="${1:-$root_dir/h3_asic/reports/H3_SRAM_POWER_MODEL_AUDIT_$(date +%Y%m%d).md}"
mkdir -p "$(dirname "$out_file")"
macros=(MEM1_256X32 MEM2_512X32 MEM2_1024X32 MEM2_4096X32)

field() {
    local pattern=$1 file=$2
    awk -v p="$pattern" '$0 ~ p { line=$0; sub(/^[^:]*:[[:space:]]*/, "", line); sub(/[;[:space:]]*$/, "", line); print line; exit }' "$file"
}

{
    echo "# H3 SRAM Liberty power-model audit"
    echo
    echo "- UTC: $(date -u +%FT%TZ)"
    echo "- PDK root: \`$pdk_root\`"
    echo
    echo "| Macro | max/min identical | voltage | temperature | leakage unit | cell leakage | sleep/retention pins | internal-power groups |"
    echo "| --- | --- | ---: | ---: | --- | ---: | ---: | ---: |"
    for macro in "${macros[@]}"; do
        max="$pdk_root/lib/max/${macro}_slow.lib"
        min="$pdk_root/lib/min/${macro}_slow.lib"
        if [[ ! -s "$max" || ! -s "$min" ]]; then
            echo "| \`$macro\` | missing view | - | - | - | - | - | - |"
            continue
        fi
        same=no
        cmp -s "$max" "$min" && same=yes
        voltage=$(field 'nom_voltage[[:space:]]*:' "$max")
        temperature=$(field 'nom_temperature[[:space:]]*:' "$max")
        leakage_unit=$(field '^[[:space:]]*leakage_power_unit[[:space:]]*:' "$max")
        # Anchor the cell property so default_cell_leakage_power and
        # k_process_cell_leakage_power cannot be mistaken for the real value.
        leakage=$(field '^[[:space:]]*cell_leakage_power[[:space:]]*:' "$max")
        low_power_pins=$(grep -Eic 'power_down|retention|sleep|shutdown' "$max" || true)
        internal_groups=$(grep -Ec '^[[:space:]]*internal_power[[:space:]]*\(' "$max" || true)
        echo "| \`$macro\` | $same | ${voltage:--} | ${temperature:--} | ${leakage_unit:--} | ${leakage:--} | $low_power_pins | $internal_groups |"
    done
    echo
    echo "## Interpretation gate"
    echo
    echo "If unrelated capacities report the same cell leakage/internal power, or if"
    echo "max and min views are byte-identical, these files are suitable for logical"
    echo "mapping/timing experiments only. Do not use their absolute SRAM power for a"
    echo "silicon claim. Obtain characterized compiler views or report macro power"
    echo "separately from logic power. A value of 100 with leakage unit 1mW means"
    echo "100mW per instantiated macro. Environment labels do not override the PVT"
    echo "embedded in the Genus database/Liberty files."
} > "$out_file"

cat "$out_file"
