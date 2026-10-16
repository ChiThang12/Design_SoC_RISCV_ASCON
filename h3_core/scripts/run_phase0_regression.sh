#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

# The firmware variant changes with CPPFLAGS, which Make cannot infer from the
# output timestamp alone. Rebuild the default image so this regression never
# accidentally boots the preceding KAT-only image.
make -C h3_fw clean all

run_tb() {
    local top="$1"
    shift
    local output="/tmp/phase0_tb.vvp"
    iverilog -g2005 -s "$top" -o "$output" "$@"
    vvp "$output"
}

run_tb tb_inst_mem_firmware h3_core/rtl/inst_mem.v h3_core/tb/tb_inst_mem_firmware.v
run_tb tb_h3_cpu_jal -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_cpu_jal.v
run_tb tb_h3_cpu_call_return -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_cpu_call_return.v
run_tb tb_h3_cpu_call_return_stall -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_cpu_call_return_stall.v
run_tb tb_h3_cpu_wfi_wake -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_cpu_wfi_wake.v
run_tb tb_h3_firmware_hello -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_firmware_hello.v
run_tb tb_h3_firmware_uart_packet -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_firmware_uart_packet.v

# KAT-only image is intentionally rebuilt for its dedicated UART assertion,
# then the default FPGA image is restored before the remaining checks finish.
make -C h3_fw clean all CPPFLAGS=-DH3_KAT_ONLY
run_tb tb_h3_firmware_kat -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_firmware_kat.v
make -C h3_fw clean all

run_tb tb_h3_power_manager h3_core/rtl/h3_power_manager.v h3_core/tb/tb_h3_power_manager.v
run_tb tb_soc_ctrl_power h3_core/rtl/soc_ctrl_slave.v h3_core/tb/tb_soc_ctrl_power.v
run_tb tb_ascon_core_nist_smoke -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_ascon_core_nist_smoke.v
run_tb tb_ascon_core_nist_boundary -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_ascon_core_nist_boundary.v
run_tb tb_ascon_dma -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_ascon_dma.v
run_tb tb_ascon_dma_pipeline_tput -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_ascon_dma_pipeline_tput.v
run_tb uart_top_tb h3_core/rtl/uart_axi_slave.v h3_core/rtl/uart_baud_gen.v \
    h3_core/rtl/uart_fifo.v h3_core/rtl/uart_tx.v h3_core/rtl/uart_rx.v \
    h3_core/rtl/uart_irq_gen.v h3_core/rtl/uart_top.v h3_core/tb/tb_uart_top.v

iverilog -g2005 -s h3_soc_top -o /tmp/h3_soc_top_elab.vvp \
    -f h3_core/filelists/h3_core_rtl.f

echo "[PASS] Phase 0 regression complete"
