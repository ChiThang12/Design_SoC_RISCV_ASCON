#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$root"

make -C h3_fw clean all

iverilog -g2012 -DH3_ENABLE_CPU_WFI_ICG -s tb_h3_firmware_uart_packet -o /tmp/h3_packet_preflight.vvp \
    -f h3_core/filelists/h3_core_rtl.f h3_core/tb/tb_h3_firmware_uart_packet.v
vvp /tmp/h3_packet_preflight.vvp

iverilog -g2012 -DH3_ENABLE_CPU_WFI_ICG -s h3_pynq_z2_top -o /tmp/h3_pynq_preflight.vvp \
    h3_fpga/tb/xilinx_primitives_stub.v -f h3_core/filelists/h3_core_rtl.f \
    h3_fpga/rtl/h3_pynq_z2_top.v

python3 h3_host/gateway_client.py --dry-run
echo "[PASS] H3 FPGA preflight complete"
