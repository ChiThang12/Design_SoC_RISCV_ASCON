#!/bin/csh -f
# Matched Joules active-DMA screening for the accepted-by-PD 250-MHz v7 run.
# The VCD is trimmed to the same 1,158-cycle secure DMA transaction window.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_250mhz_branch_compare_v7_20261016_184228"
set activity = "$project_root/h3_asic/work/xrun_250mhz_branch_compare_v7/h3_dma_active_1024_250mhz_branch_compare_v7.power.vcd"

if (! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: matching v7 Genus database is missing"
    exit 2
endif
if (! -s "$activity") then
    echo "ERROR: matching v7 active-DMA VCD is missing"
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
    echo "ERROR: 250-MHz branch-compare v7 Joules analysis failed"
    exit 2
endif

set out = "$run_dir/joules/$activity:t"
echo "H3_250MHZ_BRANCH_COMPARE_V7_JOULES_PASS OUT=$out"
exit 0
