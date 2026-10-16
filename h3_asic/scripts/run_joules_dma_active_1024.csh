#!/bin/csh -f
# Analyze the measured first active 1-KiB DMA encryption window.
# This script runs Joules only; it never invokes Genus.

source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
setenv H3_RUN_DIR "$project_root/h3_asic/work/runs/h3_cache_prune_20261014_154336"
setenv H3_ACTIVITY_FILE "$project_root/h3_asic/work/xrun_dma_active/h3_dma_active_1024.power.vcd"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_dma_packet/dut
setenv H3_VOLTAGE embedded_in_genus_db
setenv H3_PVT embedded_in_genus_db

if (! -s "$H3_ACTIVITY_FILE") then
    echo "ERROR: active-window VCD is missing: $H3_ACTIVITY_FILE"
    echo "Run csh h3_asic/scripts/run_xcelium_dma_active_1024.csh first."
    exit 2
endif

cd "$project_root"
csh h3_asic/scripts/run_joules_h3.csh
if ($status != 0) then
    echo "ERROR: active-DMA Joules analysis failed"
    exit 2
endif

echo "H3_DMA_ACTIVE_JOULES_PASS OUT=$H3_RUN_DIR/joules/$H3_ACTIVITY_FILE:t"
