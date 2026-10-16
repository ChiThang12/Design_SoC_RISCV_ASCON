#!/bin/csh -f
# Reproduce the accepted 200-MHz iterative-four-round active-DMA power screen.
# Joules only; this script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_200mhz_iter4_20261015_075246"
set activity = "$project_root/h3_asic/work/xrun_200mhz_iter4/h3_dma_active_1024_200mhz.power.vcd"

if (! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: matching 200-MHz Genus database is missing"
    exit 2
endif
if (! -s "$activity") then
    echo "ERROR: matching 200-MHz active-DMA VCD is missing"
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
    echo "ERROR: 200-MHz active-DMA Joules analysis failed"
    exit 2
endif

set out = "$run_dir/joules/$activity:t"
echo "H3_200MHZ_ITER4_JOULES_PASS OUT=$out"
exit 0
