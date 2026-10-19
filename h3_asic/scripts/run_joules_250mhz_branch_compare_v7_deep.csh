#!/bin/csh -f
# Deep hierarchy power profile for the PD-accepted 250-MHz v7 candidate.
# Joules only; it does not invoke Genus or alter the synthesized database.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_250mhz_branch_compare_v7_20261016_184228"
set db = "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"
set activity = "$project_root/h3_asic/work/xrun_250mhz_branch_compare_v7/h3_dma_active_1024_250mhz_branch_compare_v7.power.vcd"
set out = "$run_dir/joules_dma_deep/h3_dma_active_1024_250mhz_branch_compare_v7"

if (! -s "$db" || ! -s "$activity") then
    echo "ERROR: v7 database or active-DMA VCD is missing"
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
if ($status != 0) then
    echo "ERROR: v7 deep Joules analysis failed"
    exit 2
endif
echo "H3_250MHZ_BRANCH_COMPARE_V7_DEEP_JOULES_PASS OUT=$out"
exit 0
