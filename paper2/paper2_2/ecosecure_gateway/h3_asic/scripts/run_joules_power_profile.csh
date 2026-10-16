#!/bin/csh -f
# Usage: csh h3_asic/scripts/run_joules_power_profile.csh eco|perf [activity-tag]
# With a tag, the activity filename is h3_power_<profile>_<tag>.vcd.  This
# preserves prior Joules reports instead of overwriting their VCD-named folder.
if ($#argv < 1 || $#argv > 2 || ("$argv[1]" != "eco" && "$argv[1]" != "perf")) then
    echo "usage: $0 eco|perf [activity-tag]"
    exit 64
endif

source ~/.tool_setup.csh
set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set profile = "$argv[1]"
set activity_tag = ""
if ($#argv == 2) set activity_tag = "_$argv[2]"
setenv H3_RUN_DIR "$project_root/h3_asic/work/runs/h3_syn_20261013_202839"
setenv H3_ACTIVITY_FILE "$project_root/h3_asic/work/xrun_activity/h3_power_$profile$activity_tag.vcd"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_uart_packet/dut
setenv H3_VOLTAGE embedded_in_genus_db
setenv H3_PVT embedded_in_genus_db

if (! -s "$H3_ACTIVITY_FILE") then
    echo "ERROR: missing activity $H3_ACTIVITY_FILE"
    exit 2
endif
cd "$project_root"
csh h3_asic/scripts/run_joules_h3.csh
