#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENV_FILE="${H3_ASIC_ENV:-$ROOT/config/h3_asic.env}"
[[ -f "$ENV_FILE" ]] || { echo "[ERROR] Missing $ENV_FILE; copy h3_asic.env.example" >&2; exit 2; }
# shellcheck disable=SC1090
source "$ENV_FILE"
required=(H3_ROOT H3_STD_LEF H3_CELL_LEF H3_QRC_TECH H3_LIB_TYP H3_LIB_SLOW H3_LIB_FAST H3_CLOCK_PERIOD_NS H3_CLOCK_PORT H3_GENUS_LOCAL_CPUS H3_PVT_MAX H3_VOLTAGE_MAX H3_PVT_MIN H3_VOLTAGE_MIN H3_MEMORY_IMPL)
for name in "${required[@]}"; do
    [[ -n "${!name:-}" ]] || { echo "[ERROR] unset $name" >&2; exit 2; }
done
[[ "$H3_GENUS_LOCAL_CPUS" =~ ^[1-9][0-9]*$ ]] || {
    echo "[ERROR] H3_GENUS_LOCAL_CPUS must be a positive integer" >&2
    exit 2
}
for path_var in H3_STD_LEF H3_CELL_LEF H3_QRC_TECH H3_LIB_TYP H3_LIB_SLOW H3_LIB_FAST; do
    path="${!path_var}"
    [[ -f "$path" ]] || { echo "[ERROR] $path_var does not exist: $path" >&2; exit 2; }
done
case "$H3_MEMORY_IMPL" in
    inferred_standard_cell_baseline|macro_mapped|macro_mapped_*) ;;
    *) echo "[ERROR] H3_MEMORY_IMPL must be inferred_standard_cell_baseline or macro_mapped" >&2; exit 2 ;;
esac
[[ -f "$H3_ROOT/h3_core/filelists/h3_core_rtl.f" ]] || { echo "[ERROR] canonical RTL filelist missing" >&2; exit 2; }
mkdir -p "$H3_ASIC_WORK"
if grep -REn 'ram_style|ram_decomp|ASYNC_REG' "$H3_ROOT/h3_core/rtl" --include='*.v' >/dev/null; then
    echo "[ERROR] FPGA-only synthesis attributes remain in h3_core/rtl" >&2
    grep -REn 'ram_style|ram_decomp|ASYNC_REG' "$H3_ROOT/h3_core/rtl" --include='*.v' >&2
    exit 2
fi
if command -v iverilog >/dev/null 2>&1; then
    (
        cd "$H3_ROOT"
        iverilog -g2012 -DSYNTHESIS -DASIC_SRAM_MACRO -i -s "$H3_TOP" -c h3_core/filelists/h3_core_rtl.f \
            -o "$H3_ASIC_WORK/.${H3_TOP}.syntax_check.out"
    ) || { echo "[ERROR] ASIC RTL syntax/elaboration preflight failed" >&2; exit 2; }
    echo "[PASS] ASIC RTL syntax/elaboration preflight ($H3_TOP, SYNTHESIS + ASIC_SRAM_MACRO defined)"
else
    echo "[WARN] iverilog is unavailable; Genus will perform the RTL syntax check"
fi
echo "[PASS] ASIC inputs, canonical RTL filelist, and declared memory implementation are present"
