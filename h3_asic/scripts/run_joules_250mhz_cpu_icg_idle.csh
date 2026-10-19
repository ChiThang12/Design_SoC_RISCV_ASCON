#!/bin/csh -f
# Matched idle-only Joules screen for the completed CPU-only ICG Stage-B DB.
# Joules only: this never invokes Genus and never regenerates activity.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_250mhz_cpu_icg_stageb_20261017_081231"
set activity = "$project_root/h3_asic/work/xrun_activity/h3_cpu_icg_idle.vcd"

if (! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: matching CPU-ICG Stage-B Genus database is missing"
    exit 2
endif
if (! -s "$activity") then
    echo "ERROR: CPU-ICG idle VCD is missing; run run_xcelium_cpu_icg_idle.csh first"
    exit 2
endif

setenv H3_RUN_DIR "$run_dir"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_uart_packet/dut
setenv H3_VOLTAGE embedded_in_genus_db
setenv H3_PVT embedded_in_genus_db

cd "$project_root"
csh h3_asic/scripts/run_joules_h3.csh
if ($status != 0) then
    echo "ERROR: CPU-ICG idle Joules analysis failed"
    exit 2
endif

set out = "$run_dir/joules/$activity:t"
echo "H3_250MHZ_CPU_ICG_IDLE_JOULES_PASS OUT=$out"
exit 0
