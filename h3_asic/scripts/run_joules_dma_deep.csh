#!/bin/csh -f
# Read-only baseline DMA hotspot profile.  Uses the fixed 50,000-cycle ECO VCD.
source ~/.tool_setup.csh
set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_syn_20261013_202839"
set activity = "$project_root/h3_asic/work/xrun_activity/h3_power_eco_fixed50k.vcd"
set out = "$run_dir/joules_dma_deep/h3_power_eco_fixed50k"
set db = "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"
if (! -e "$db" || ! -e "$activity") then
    echo "ERROR: baseline DB or fixed-window ECO VCD is missing"
    exit 2
endif
mkdir -p "$out"
setenv H3_JOULES_DB "$db"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_uart_packet/dut
setenv H3_JOULES_OUT "$out"
/root/cadence/installs/DDIEXPORT23/JSTUDIO231/bin/joules \
    -files "$project_root/h3_asic/scripts/run_joules_dma_deep.tcl" \
    -log "$out/joules.log"
exit $status
