#!/bin/csh -f
# Usage: csh h3_asic/scripts/run_joules_cache_prune.csh <Genus-run-dir> eco|perf
# Run only after the cache-prune Genus run passes timing/DRC review.
if ($#argv != 2) then
    echo "usage: $0 <Genus-run-dir> eco|perf"
    exit 64
endif
if ("$argv[2]" != "eco" && "$argv[2]" != "perf") then
    echo "usage: $0 <Genus-run-dir> eco|perf"
    exit 64
endif

source ~/.tool_setup.csh
set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$argv[1]"
set profile = "$argv[2]"

if ("$run_dir" !~ /*) set run_dir = "$project_root/h3_asic/work/runs/$run_dir"
set activity = "$project_root/h3_asic/work/xrun_cache_prune/h3_cache_prune_$profile.vcd"
if (! -s "$activity") then
    echo "ERROR: missing candidate activity $activity"
    exit 2
endif
if (! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: incomplete cache-prune Genus DB under $run_dir"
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
