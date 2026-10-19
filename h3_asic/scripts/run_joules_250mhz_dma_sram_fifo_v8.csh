#!/bin/csh -f
# Matched active-DMA power screen for the newest completed v8 Genus run.
# This script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = `find "$project_root/h3_asic/work/runs" -maxdepth 1 -type d -name 'h3_250mhz_dma_sram_fifo_v8_*' -print | sort | tail -1`
set activity = "$project_root/h3_asic/work/xrun_250mhz_dma_sram_fifo_v8/h3_dma_active_1024_250mhz_dma_sram_fifo_v8.power.vcd"

if ("$run_dir" == "" || ! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: no completed DMA SRAM-FIFO v8 Genus database found"
    exit 2
endif
if (! -s "$activity") then
    echo "ERROR: matching DMA SRAM-FIFO v8 activity is missing"
    exit 2
endif

setenv H3_RUN_DIR "$run_dir"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_dma_packet/dut
setenv H3_VOLTAGE embedded_in_genus_db
setenv H3_PVT embedded_in_genus_db

cd "$project_root"
csh h3_asic/scripts/run_joules_h3.csh
if ($status != 0) then
    echo "ERROR: DMA SRAM-FIFO v8 Joules analysis failed"
    exit 2
endif
echo "H3_250MHZ_DMA_SRAM_FIFO_V8_JOULES_PASS RUN_DIR=$run_dir"
exit 0
