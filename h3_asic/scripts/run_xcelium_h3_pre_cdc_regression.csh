#!/bin/csh -f
# Reproducible Xcelium-only gate for the canonical H3 RTL before clock-domain
# partitioning. This script never invokes Genus and never reuses an old xrun
# library. Every test gets its own timestamped elaboration directory and log.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set stamp = `date +%Y%m%d_%H%M%S`
set run_dir = "$project_root/h3_asic/work/xrun_pre_cdc_$stamp"
set summary = "$run_dir/RUN_SUMMARY.txt"

mkdir -p "$run_dir"
cd "$project_root"
echo "run_id=xrun_pre_cdc_$stamp" >! "$summary"
echo "tool=$xrun_bin" >> "$summary"
echo "rtl_filelist=h3_core/filelists/h3_core_rtl.f" >> "$summary"
echo "scope=single-clock H3 plus standalone clk_reset_ctrl AON/ICG" >> "$summary"

set names = ( \
    firmware_kat \
    firmware_dma_250mhz \
    firmware_uart_context_power \
    nist_boundary \
    dma_pipeline_stress \
    cpu_jal \
    cpu_call_return \
    cpu_call_return_stall \
    cpu_branch_compare_v7 \
    cpu_wfi_wake \
    power_manager \
    soc_ctrl_power \
)
set tbs = ( \
    h3_core/tb/tb_h3_firmware_kat.v \
    h3_core/tb/tb_h3_firmware_dma_packet.v \
    h3_core/tb/tb_h3_firmware_uart_packet.v \
    h3_core/tb/tb_ascon_core_nist_boundary.v \
    h3_core/tb/tb_ascon_dma_pipeline_tput.v \
    h3_core/tb/tb_h3_cpu_jal.v \
    h3_core/tb/tb_h3_cpu_call_return.v \
    h3_core/tb/tb_h3_cpu_call_return_stall.v \
    h3_asic/tests/tb_cpu_branch_compare_v7.v \
    h3_core/tb/tb_h3_cpu_wfi_wake.v \
    h3_core/tb/tb_h3_power_manager.v \
    h3_core/tb/tb_soc_ctrl_power.v \
)
set tops = ( \
    tb_h3_firmware_kat \
    tb_h3_firmware_dma_packet \
    tb_h3_firmware_uart_packet \
    tb_ascon_core_nist_boundary \
    tb_ascon_dma_pipeline_tput \
    tb_h3_cpu_jal \
    tb_h3_cpu_call_return \
    tb_h3_cpu_call_return_stall \
    tb_cpu_branch_compare_v7 \
    tb_h3_cpu_wfi_wake \
    tb_h3_power_manager \
    tb_soc_ctrl_power \
)
set markers = ( \
    "[PASS] CPU firmware triggered ASCON NIST KAT" \
    "[PASS] firmware DMA UART 1024 B encrypt/decrypt/tamper" \
    "[PASS] UART packet contexts, encrypt, tamper, power-mode, metrics, and CRC-reject paths" \
    "=== NIST boundary regression: 74 PASS, 0 FAIL ===" \
    "=== DMA stress regression: 7 PASS, 0 FAIL ===" \
    "[PASS] CPU JAL redirect and pipeline flush" \
    "[PASS] CPU JAL/JALR call-return" \
    "[PASS] CPU call-return survives fetch stalls" \
    "[PASS] v7 branch compare: 13/13 conditions, MEM/WB forwarding and load-use stall" \
    "[PASS] CPU resumes from level WFI wake without IRQ" \
    "[PASS] h3_power_manager ECO/PERF accounting" \
    "[PASS] soc_ctrl POWER_CTRL register map" \
)

@ i = 1
while ($i <= $#names)
    set name = "$names[$i]"
    set test_dir = "$run_dir/$name"
    set log = "$test_dir/xrun.log"
    set defs = ""
    if ("$name" == "firmware_dma_250mhz") set defs = "-define H3_TARGET_250MHZ_ACTIVITY"
    if ("$name" == "nist_boundary") set defs = "-define H3_ITER4"
    mkdir -p "$test_dir"
    echo "[H3] RUN $name"
    "$xrun_bin" -64bit -sv $defs \
        -f h3_core/filelists/h3_core_rtl.f "$tbs[$i]" \
        -top "$tops[$i]" \
        -xmlibdirname "$test_dir/xcelium.d" \
        -l "$log"
    set rc = $status
    if ($rc != 0) then
        echo "FAIL $name xrun_status=$rc" >> "$summary"
        echo "ERROR: $name failed; see $log"
        exit 2
    endif
    grep -F "$markers[$i]" "$log" >& /dev/null
    if ($status != 0) then
        echo "FAIL $name missing_pass_marker" >> "$summary"
        echo "ERROR: $name PASS marker missing; see $log"
        exit 2
    endif
    grep -F "[FAIL]" "$log" >& /dev/null
    if ($status == 0) then
        echo "FAIL $name contains_fail_marker" >> "$summary"
        echo "ERROR: $name contains a FAIL marker; see $log"
        exit 2
    endif
    echo "PASS $name" >> "$summary"
    @ i++
end

# ASIC SRAM wrapper/macro behavioral contract.
set name = "authstage_sram_macro"
set test_dir = "$run_dir/$name"
set log = "$test_dir/xrun.log"
mkdir -p "$test_dir"
"$xrun_bin" -64bit -sv -access +rwc -define ASIC_SRAM_MACRO \
    h3_asic/tests/sram_macro_models.v \
    h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/h3_auth_stage_sram.v \
    h3_asic/tests/tb_h3_auth_stage_sram.v \
    -top tb_h3_auth_stage_sram \
    -xmlibdirname "$test_dir/xcelium.d" -l "$log"
if ($status != 0) then
    echo "FAIL $name" >> "$summary"
    exit 2
endif
grep -F "PASS tb_h3_auth_stage_sram" "$log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

# DMA SRAM-backed FIFO FWFT/look-ahead contract in both wrapper modes.
set name = "dma_sram_fifo_v8"
set test_dir = "$run_dir/$name"
mkdir -p "$test_dir/rtl" "$test_dir/macro"
"$xrun_bin" -64bit -sv \
    h3_core/rtl/h3_sram_macros.v h3_core/rtl/sync_fifo.v \
    h3_asic/tests/tb_dma_sram_fifo_v8.sv \
    -top tb_dma_sram_fifo_v8 \
    -xmlibdirname "$test_dir/rtl/xcelium.d" -l "$test_dir/rtl/xrun.log"
if ($status != 0) then
    echo "FAIL $name rtl_mode" >> "$summary"
    exit 2
endif
grep -F "PASS tb_dma_sram_fifo_v8" "$test_dir/rtl/xrun.log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name rtl_mode_missing_pass_marker" >> "$summary"
    exit 2
endif
"$xrun_bin" -64bit -sv -define ASIC_SRAM_MACRO \
    h3_asic/tests/sram_macro_models.v h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/sync_fifo.v h3_asic/tests/tb_dma_sram_fifo_v8.sv \
    -top tb_dma_sram_fifo_v8 \
    -xmlibdirname "$test_dir/macro/xcelium.d" -l "$test_dir/macro/xrun.log"
if ($status != 0) then
    echo "FAIL $name macro_mode" >> "$summary"
    exit 2
endif
grep -F "PASS tb_dma_sram_fifo_v8" "$test_dir/macro/xrun.log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name macro_mode_missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

# Directed v5 multiplier enable/hold behavior at a 250-MHz test clock.
set name = "multiplier_enable_v5"
set test_dir = "$run_dir/$name"
set log = "$test_dir/xrun.log"
mkdir -p "$test_dir"
"$xrun_bin" -64bit -sv \
    h3_core/rtl/riscv_multiplier.v \
    h3_asic/tests/tb_riscv_multiplier_enable_v5.v \
    -top tb_riscv_multiplier_enable_v5 \
    -xmlibdirname "$test_dir/xcelium.d" -l "$log"
if ($status != 0) then
    echo "FAIL $name" >> "$summary"
    exit 2
endif
grep -F "[PASS] multiplier v5 valid/hold/operand-enable behavior" "$log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

# Stage-B CPU-only ICG: WFI plus quiescence must stop only the pipeline clock,
# and a retained AON wake must reopen it long enough to resume execution.
set name = "cpu_wfi_icg_stageb"
set test_dir = "$run_dir/$name"
set log = "$test_dir/xrun.log"
mkdir -p "$test_dir"
"$xrun_bin" -64bit -sv \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_asic/tests/tb_h3_cpu_wfi_icg_stageb.v \
    -top tb_h3_cpu_wfi_icg_stageb \
    -xmlibdirname "$test_dir/xcelium.d" -l "$log"
if ($status != 0) then
    echo "FAIL $name" >> "$summary"
    exit 2
endif
grep -F "[PASS] CPU-only Stage-B ICG WFI/quiescent/wake protocol" "$log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

# Full-SoC CPU ICG workload: the existing UART/context/ECO firmware test with
# the default-off Stage-B parameter explicitly enabled.
set name = "firmware_uart_context_power_icg"
set test_dir = "$run_dir/$name"
set log = "$test_dir/xrun.log"
mkdir -p "$test_dir"
"$xrun_bin" -64bit -sv -define H3_ENABLE_CPU_WFI_ICG \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_h3_firmware_uart_packet.v \
    -top tb_h3_firmware_uart_packet \
    -xmlibdirname "$test_dir/xcelium.d" -l "$log"
if ($status != 0) then
    echo "FAIL $name" >> "$summary"
    exit 2
endif
grep -F "[PASS] UART packet contexts, encrypt, tamper, power-mode, metrics, and CRC-reject paths" "$log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

# Integrated H3 Stage-A AON/reset/UART-wake handshake.  It remains a
# same-clock structural integration test; asynchronous CDC is introduced only
# after the CPU-gate protocol has a dedicated candidate and constraints.
set name = "h3_soc_aon_wake_stagea"
set test_dir = "$run_dir/$name"
set log = "$test_dir/xrun.log"
mkdir -p "$test_dir"
"$xrun_bin" -64bit -sv \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_asic/tests/tb_h3_aon_clock_reset_ctrl.v \
    h3_asic/tests/tb_h3_soc_aon_wake_stagea.v \
    -top tb_h3_soc_aon_wake_stagea \
    -xmlibdirname "$test_dir/xcelium.d" -l "$log"
if ($status != 0) then
    echo "FAIL $name" >> "$summary"
    exit 2
endif
grep -F "[PASS] H3 SoC AON UART wake Stage-A integration" "$log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

# Standalone AON/reset/ICG controller. This proves the reusable block only;
# h3_soc_top remains single-clock until a later explicit integration candidate.
set name = "clk_reset_ctrl_aon_icg"
set test_dir = "$run_dir/$name"
set log = "$test_dir/xrun.log"
mkdir -p "$test_dir"
"$xrun_bin" -64bit -sv -access +rwc \
    clk_reset_ctrl/tb/tb_clk_reset_ctrl.v \
    -top tb_clk_reset_ctrl \
    -xmlibdirname "$test_dir/xcelium.d" -l "$log"
if ($status != 0) then
    echo "FAIL $name" >> "$summary"
    exit 2
endif
grep -F "DONE  -- PASS: 68  |  FAIL: 0  |  TOTAL: 68" "$log" >& /dev/null
if ($status != 0) then
    echo "FAIL $name missing_pass_marker" >> "$summary"
    exit 2
endif
echo "PASS $name" >> "$summary"

echo "RESULT=PASS" >> "$summary"
echo "H3_XCELIUM_PRE_CDC_REGRESSION_PASS RUN_DIR=$run_dir"
cat "$summary"
exit 0
