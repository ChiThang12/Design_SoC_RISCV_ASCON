#!/bin/csh -f
# Directed SRAM-FIFO gate. Runs both behavioral-wrapper and ASIC-macro modes.
# This script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_dma_sram_fifo_v8"
mkdir -p "$work_dir/rtl" "$work_dir/macro"
cd "$project_root"

"$xrun_bin" -64bit -sv \
    h3_core/rtl/h3_sram_macros.v h3_core/rtl/sync_fifo.v \
    h3_asic/tests/tb_dma_sram_fifo_v8.sv \
    -top tb_dma_sram_fifo_v8 -xmlibdirname "$work_dir/rtl/xcelium.d" \
    -l "$work_dir/rtl/xrun.log"
if ($status != 0) exit 2
grep 'PASS tb_dma_sram_fifo_v8' "$work_dir/rtl/xrun.log"
if ($status != 0) exit 2

"$xrun_bin" -64bit -sv -define ASIC_SRAM_MACRO \
    h3_asic/tests/sram_macro_models.v h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/sync_fifo.v h3_asic/tests/tb_dma_sram_fifo_v8.sv \
    -top tb_dma_sram_fifo_v8 -xmlibdirname "$work_dir/macro/xcelium.d" \
    -l "$work_dir/macro/xrun.log"
if ($status != 0) exit 2
grep 'PASS tb_dma_sram_fifo_v8' "$work_dir/macro/xrun.log"
if ($status != 0) exit 2

echo "H3_DMA_SRAM_FIFO_V8_XCELIUM_PASS"
exit 0
