#!/bin/csh -f
# Reproducible Phase-5A baseline Joules run using the passing firmware KAT VCD.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
setenv H3_RUN_DIR "$project_root/h3_asic/work/runs/h3_syn_20261013_202839"
setenv H3_ACTIVITY_FILE "$project_root/h3_asic/work/xrun_activity/h3_soc_top_activity.vcd"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_kat/dut
setenv H3_VOLTAGE embedded_in_genus_db
setenv H3_PVT embedded_in_genus_db

cd "$project_root"
csh h3_asic/scripts/run_joules_h3.csh
