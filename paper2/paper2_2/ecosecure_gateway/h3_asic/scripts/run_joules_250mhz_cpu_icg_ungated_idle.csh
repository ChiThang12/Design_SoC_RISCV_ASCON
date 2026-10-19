#!/bin/csh -f
# Joules-only matched reference. Replace RUN_DIR after user-run Genus completes.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
if (! $?H3_UNGATED_RUN_DIR) then
    echo "ERROR: setenv H3_UNGATED_RUN_DIR to completed h3_250mhz_cpu_icg_ungated_ref run"
    exit 2
endif
set run_dir = "$H3_UNGATED_RUN_DIR"
set activity = "$project_root/h3_asic/work/xrun_activity/h3_cpu_ungated_idle.vcd"

if (! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: matching ungated-reference Genus database is missing"
    exit 2
endif
if (! -s "$activity") then
    echo "ERROR: CPU ungated-idle VCD is missing; run run_xcelium_cpu_ungated_idle.csh first"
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
    echo "ERROR: CPU ungated-idle Joules analysis failed"
    exit 2
endif
echo "H3_250MHZ_CPU_ICG_UNGATED_IDLE_JOULES_PASS OUT=$H3_RUN_DIR/joules/$activity:t"
exit 0
