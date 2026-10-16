#!/bin/csh -f
# Joules only; consumes the completed user-run Genus DB and measured VCD.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_sram_port_icg_20261014_190326"
set activity = "$project_root/h3_asic/work/xrun_dma_active/h3_dma_active_1024.power.vcd"
set db = "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"
set out = "$run_dir/joules/h3_dma_active_1024"

if (! -s "$db" || ! -s "$activity") then
    echo "ERROR: candidate DB or active-DMA VCD is missing"
    exit 2
endif

mkdir -p "$out"
setenv H3_JOULES_DB "$db"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_dma_packet/dut
setenv H3_JOULES_OUT "$out"

/root/cadence/installs/DDIEXPORT23/JSTUDIO231/bin/joules \
    -files "$project_root/h3_asic/scripts/run_joules_sram_port_icg.tcl" \
    -log "$out/joules.log"
exit $status
