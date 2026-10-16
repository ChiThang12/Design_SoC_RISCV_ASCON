#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT="${TMPDIR:-/tmp}/h3_asic_rtl_tests"
mkdir -p "$OUT"

command -v iverilog >/dev/null || {
    echo "[ERROR] iverilog is required for local ASIC-wrapper regression" >&2
    exit 2
}

run_test() {
    local name="$1"
    shift
    iverilog -g2012 -DASIC_SRAM_MACRO -o "$OUT/$name.vvp" "$@"
    vvp "$OUT/$name.vvp"
}

cd "$ROOT"
run_test auth_stage \
    h3_asic/tests/sram_macro_models.v \
    h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/h3_auth_stage_sram.v \
    h3_asic/tests/tb_h3_auth_stage_sram.v
run_test main_sram \
    h3_asic/tests/sram_macro_models.v \
    h3_core/rtl/h3_sram_macros.v \
    h3_asic/tests/tb_h3_sram_macros.v
run_test inst_mem_protocol \
    h3_asic/tests/sram_macro_models.v \
    h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/inst_mem.v \
    h3_asic/tests/tb_inst_mem_macro.v
run_test uart_boot \
    h3_core/rtl/uart_boot_ctrl.v \
    h3_asic/tests/tb_uart_boot_ctrl.v
run_test cache_data \
    h3_asic/tests/sram_macro_models.v \
    h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/icache_data_array.v \
    h3_core/rtl/dcache_data_array.v \
    h3_asic/tests/tb_cache_data_macro.v

iverilog -g2012 -DASIC_SRAM_MACRO -s tb_dcache -o "$OUT/dcache.vvp" \
    h3_asic/tests/sram_macro_models.v -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_dcache.v
vvp "$OUT/dcache.vvp" > "$OUT/dcache.log"
grep -q 'SUMMARY: 59 PASS  /  0 FAIL  /  59 TOTAL' "$OUT/dcache.log" || {
    tail -80 "$OUT/dcache.log" >&2
    echo "[ERROR] full D-cache macro regression failed" >&2
    exit 1
}
echo "[PASS] full D-cache macro regression (59 checks)"

iverilog -g2012 -DSYNTHESIS -s h3_soc_top -o "$OUT/h3_behavioral.vvp" \
    -c h3_core/filelists/h3_core_rtl.f
iverilog -g2012 -DSYNTHESIS -DASIC_SRAM_MACRO -i -s h3_soc_top \
    -o "$OUT/h3_asic.vvp" -c h3_core/filelists/h3_core_rtl.f
echo "[PASS] ASIC macro-wrapper regression and both top-level elaboration modes"
