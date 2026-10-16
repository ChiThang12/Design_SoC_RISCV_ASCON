#!/bin/csh -f
# Deep hierarchy breakdown for the measured active 1-KiB DMA window.
# This script runs Joules only; it never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_cache_prune_20261014_154336"
set activity = "$project_root/h3_asic/work/xrun_dma_active/h3_dma_active_1024.power.vcd"
set out = "$run_dir/joules_dma_deep/h3_dma_active_1024"
set db = "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"

if (! -s "$db" || ! -s "$activity") then
    echo "ERROR: cache-prune DB or active-window DMA VCD is missing"
    exit 2
endif

mkdir -p "$out"
setenv H3_JOULES_DB "$db"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_dma_packet/dut
setenv H3_JOULES_OUT "$out"

/root/cadence/installs/DDIEXPORT23/JSTUDIO231/bin/joules \
    -files "$project_root/h3_asic/scripts/run_joules_dma_deep.tcl" \
    -log "$out/joules.log"
exit $status
