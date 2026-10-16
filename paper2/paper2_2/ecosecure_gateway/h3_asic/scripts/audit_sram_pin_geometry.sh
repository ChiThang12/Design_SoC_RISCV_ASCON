#!/usr/bin/env bash
# Read-only Phase-1 audit of SRAM Liberty/LEF signal pins, directions, widths
# and basic LEF geometry.  It does not modify PDK collateral.
set -euo pipefail

root_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
pdk_root="${H3_PDK_ROOT:-/home/thangdtc.23ce/synthesis_cnx_vku/LIBS}"
out_file="${1:-$root_dir/h3_asic/reports/H3_SRAM_PIN_GEOMETRY_AUDIT_$(date +%Y%m%d).md}"
mkdir -p "$(dirname "$out_file")"

macros=(MEM1_256X32 MEM2_512X32 MEM2_1024X32 MEM2_4096X32)
addr_widths=(8 9 10 12)
ports=(1 2 2 2)
depths=(256 512 1024 4096)
fail=0
warn=0

lib_group_has() {
    local file=$1 kind=$2 name=$3 pattern=$4
    awk -v kind="$kind" -v name="$name" '
        $0 ~ "^[[:space:]]{4}" kind "[[:space:]]*\\([[:space:]]*" name "[[:space:]]*\\)" {active=1; next}
        active && $0 ~ "^[[:space:]]{4}(pin|bus)[[:space:]]*\\(" {exit}
        active {print}
    ' "$file" | grep -Eq "$pattern"
}

lef_pin_has() {
    local file=$1 pin=$2 pattern=$3
    awk -v pin="$pin" '
        $1 == "PIN" && $2 == pin {active=1}
        active {print}
        active && $1 == "END" && $2 == pin {exit}
    ' "$file" | grep -Eq "$pattern"
}

{
    echo "# H3 SRAM Liberty/LEF pin and geometry audit"
    echo
    echo "- UTC: $(date -u +%FT%TZ)"
    echo "- PDK root: \`$pdk_root\`"
    echo "- Scope: max/min Liberty signal interface and LEF pin/RECT presence"
    echo
    echo "| Macro | Expected interface | Liberty max/min | LEF pins/directions/geometry | SIZE | memory() metadata | Result |"
    echo "| --- | --- | --- | --- | --- | --- | --- |"

    for idx in "${!macros[@]}"; do
        macro=${macros[$idx]}
        aw=${addr_widths[$idx]}
        nports=${ports[$idx]}
        depth=${depths[$idx]}
        max="$pdk_root/lib/max/${macro}_slow.lib"
        min="$pdk_root/lib/min/${macro}_slow.lib"
        lef="$pdk_root/lef/${macro}.lef"
        lib_ok=yes
        lef_ok=yes
        size_ok=yes
        meta=match

        if [[ ! -s $max || ! -s $min || ! -s $lef ]]; then
            lib_ok=no; lef_ok=no; size_ok=no
        else
            if (( nports == 1 )); then
                scalars=(CK CE WE)
                in_buses=(A D)
                out_buses=(Q)
            else
                scalars=(CK1 CE1 WE1 CK2 CE2 WE2)
                in_buses=(A1 D1 A2 D2)
                out_buses=(Q1 Q2)
            fi

            for lib in "$max" "$min"; do
                grep -Eq "bit_width[[:space:]]*:[[:space:]]*$aw[[:space:]]*;" "$lib" || lib_ok=no
                grep -Eq 'bit_width[[:space:]]*:[[:space:]]*32[[:space:]]*;' "$lib" || lib_ok=no
                for pin in "${scalars[@]}"; do
                    lib_group_has "$lib" pin "$pin" 'direction[[:space:]]*:[[:space:]]*input' || lib_ok=no
                done
                for bus in "${in_buses[@]}"; do
                    lib_group_has "$lib" bus "$bus" 'direction[[:space:]]*:[[:space:]]*input' || lib_ok=no
                done
                for bus in "${out_buses[@]}"; do
                    lib_group_has "$lib" bus "$bus" 'direction[[:space:]]*:[[:space:]]*output' || lib_ok=no
                done
            done

            for pin in "${scalars[@]}"; do
                lef_pin_has "$lef" "$pin" 'DIRECTION[[:space:]]+INPUT' || lef_ok=no
                lef_pin_has "$lef" "$pin" 'RECT[[:space:]]' || lef_ok=no
            done
            for port in $(seq 1 "$nports"); do
                [[ $nports -eq 1 ]] && suffix="" || suffix=$port
                for bit in $(seq 0 $((aw - 1))); do
                    pin="A${suffix}[$bit]"
                    lef_pin_has "$lef" "$pin" 'DIRECTION[[:space:]]+INPUT' || lef_ok=no
                    lef_pin_has "$lef" "$pin" 'RECT[[:space:]]' || lef_ok=no
                done
                for bit in $(seq 0 31); do
                    for stem in D; do
                        pin="${stem}${suffix}[$bit]"
                        lef_pin_has "$lef" "$pin" 'DIRECTION[[:space:]]+INPUT' || lef_ok=no
                        lef_pin_has "$lef" "$pin" 'RECT[[:space:]]' || lef_ok=no
                    done
                    pin="Q${suffix}[$bit]"
                    lef_pin_has "$lef" "$pin" 'DIRECTION[[:space:]]+OUTPUT' || lef_ok=no
                    lef_pin_has "$lef" "$pin" 'RECT[[:space:]]' || lef_ok=no
                done
            done

            grep -Eq '^[[:space:]]*SIZE[[:space:]]+[0-9.]+[[:space:]]+BY[[:space:]]+[0-9.]+[[:space:]]*;' "$lef" || size_ok=no

            declared_aw=$(awk '/address_width[[:space:]]*:/ {gsub(/;/, "", $3); print $3; exit}' "$max")
            if [[ $declared_aw != "$aw" ]]; then
                meta="WARN declares ${declared_aw}, bus ${aw}"
                warn=1
            fi
        fi

        result=PASS
        if [[ $lib_ok != yes || $lef_ok != yes || $size_ok != yes ]]; then
            result=FAIL
            fail=1
        elif [[ $meta == WARN* ]]; then
            result="PASS WITH WARNING"
        fi
        if (( nports == 1 )); then
            iface="1P A[$aw] D/Q[32] CK/CE/WE"
        else
            iface="2P A1/A2[$aw] D/Q[32] CK/CE/WE"
        fi
        echo "| \`$macro\` | $iface | $lib_ok | $lef_ok | $size_ok | $meta | **$result** |"
    done

    echo
    if (( fail )); then
        echo "**Overall: FAIL.** At least one logical/physical signal interface is incomplete."
    elif (( warn )); then
        echo "**Overall: PASS WITH PDK METADATA WARNINGS.** Signal buses, directions and"
        echo "LEF geometry agree, but some Liberty \`memory().address_width\` fields do"
        echo "not match their actual ADDRESS bus. Do not edit vendor files; record this"
        echo "limitation and confirm tool import/macro pin binding in Genus and Innovus."
    else
        echo "**Overall: PASS.** Signal interfaces and basic LEF geometry agree."
    fi
} > "$out_file"

cat "$out_file"
exit "$fail"
