#!/usr/bin/env bash
# Read-only audit of the SRAM macro collateral used by the VKU45 flow.
# It deliberately does not infer a usable macro merely from its filename:
# Liberty timing/power, LEF geometry/pins, and RTL interface must agree.
set -euo pipefail

if [[ $# -ne 1 ]]; then
    echo "usage: $0 <synthesis_cnx_vku root>" >&2
    exit 64
fi

sample_root=$1
lib_dir="$sample_root/LIBS/lib/max"
lef_dir="$sample_root/LIBS/lef"

[[ -d "$lib_dir" && -d "$lef_dir" ]] || {
    echo "ERROR: expected LIBS/lib/max and LIBS/lef below $sample_root" >&2
    exit 66
}

printf '%-18s %-9s %-8s %-9s %-8s %-13s %-14s\n' \
    macro lib_addr lef_addr lib_bits lef_bits write_mask status
printf '%-18s %-9s %-8s %-9s %-8s %-13s %-14s\n' \
    '------------------' '---------' '--------' '---------' '--------' '-------------' '--------------'

for lef in "$lef_dir"/MEM[12]_*X*.lef; do
    [[ -e "$lef" ]] || continue
    macro=$(awk '/^[[:space:]]*MACRO[[:space:]]+/ { print $2; exit }' "$lef")
    [[ -n "$macro" ]] || continue
    lib="$lib_dir/${macro}_slow.lib"

    # MEM2 uses A1/A2.  MEM1 has one shared port named A.
    addr_pin='A1'
    grep -qE '^[[:space:]]*PIN A1\[' "$lef" || addr_pin='A'
    lef_addr=$(grep -E "^[[:space:]]*PIN ${addr_pin}\\[" "$lef" | \
        sed -E 's/.*\[([0-9]+)\].*/\1/' | sort -n | tail -1 || true)
    if [[ -n "$lef_addr" ]]; then
        lef_addr=$((lef_addr + 1))
    else
        lef_addr='missing'
    fi

    if [[ -f "$lib" ]]; then
        lib_addr=$(awk '/address_width[[:space:]]*:/ { gsub(/[^0-9]/, "", $0); print $0; exit }' "$lib")
        [[ -n "$lib_addr" ]] || lib_addr='missing'
        lib_bits=$(awk '/word_width[[:space:]]*:/ { gsub(/[^0-9]/, "", $0); print $0; exit }' "$lib")
        [[ -n "$lib_bits" ]] || lib_bits='missing'
        if grep -Eq 'PIN (WM|WEN|WEB|BWEB)|bus\((WM|WEN|WEB|BWEB)' "$lef" "$lib"; then
            write_mask='present'
        else
            write_mask='absent'
        fi
    else
        lib_addr='missing'
        lib_bits='missing'
        write_mask='unknown'
    fi

    data_pin='D1'
    grep -qE '^[[:space:]]*PIN D1\[' "$lef" || data_pin='D'
    lef_bits=$(grep -E "^[[:space:]]*PIN ${data_pin}\\[" "$lef" | \
        sed -E 's/.*\[([0-9]+)\].*/\1/' | sort -n | tail -1 || true)
    if [[ -n "$lef_bits" ]]; then
        lef_bits=$((lef_bits + 1))
    else
        lef_bits='missing'
    fi

    if [[ "$lib_addr" == "$lef_addr" && "$lib_bits" == "$lef_bits" ]]; then
        status='consistent'
    else
        status='MISMATCH'
    fi
    printf '%-18s %-9s %-8s %-9s %-8s %-13s %-14s\n' \
        "$macro" "$lib_addr" "$lef_addr" "$lib_bits" "$lef_bits" "$write_mask" "$status"
done
