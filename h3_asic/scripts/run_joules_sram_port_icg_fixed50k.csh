#!/bin/csh -f
# Joules-only matched ECO/PERF screening for the synthesized SRAM-port ICG DB.
# The VCDs are the already validated, cycle-identical 50,000-cycle captures.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_sram_port_icg_20261014_190326"
set db = "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"
set joules_bin = "/root/cadence/installs/DDIEXPORT23/JSTUDIO231/bin/joules"

if (! -s "$db") then
    echo "ERROR: candidate Genus DB is missing: $db"
    exit 2
endif
if (! -x "$joules_bin") then
    echo "ERROR: Joules binary is not executable: $joules_bin"
    exit 2
endif

foreach profile (eco perf)
    set activity = "$project_root/h3_asic/work/xrun_activity/h3_power_${profile}_fixed50k.vcd"
    set out = "$run_dir/joules/h3_power_${profile}_fixed50k"
    if (! -s "$activity") then
        echo "ERROR: validated fixed-window VCD is missing: $activity"
        exit 2
    endif

    mkdir -p "$out"
    setenv H3_JOULES_DB "$db"
    setenv H3_ACTIVITY_FILE "$activity"
    setenv H3_ACTIVITY_FORMAT vcd
    setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_uart_packet/dut
    setenv H3_JOULES_OUT "$out"

    echo "[H3] Running SRAM-port ICG fixed50k profile: $profile"
    "$joules_bin" -files "$project_root/h3_asic/scripts/run_joules_h3.tcl" \
        -log "$out/joules.log"
    if ($status != 0) then
        echo "ERROR: Joules failed for $profile"
        exit 3
    endif
end

echo "[H3] SRAM-port ICG fixed50k ECO/PERF reports complete"
exit 0
