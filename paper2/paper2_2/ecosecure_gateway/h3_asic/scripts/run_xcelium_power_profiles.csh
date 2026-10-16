#!/bin/csh -f
# Generate matched full-SoC ECO and PERF VCDs from the passing UART packet TB.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set activity_dir = "$project_root/h3_asic/work/xrun_activity"

mkdir -p "$activity_dir"
cd "$project_root"
foreach profile (eco perf)
    rm -f "$activity_dir/h3_power_$profile.vcd"
    set defs = "-define H3_POWER_DUMP -define H3_POWER_PROFILE_ONLY"
    if ("$profile" == "perf") set defs = "$defs -define H3_POWER_PROFILE_PERF"
    "$xrun_bin" -64bit -sv -access +rwc $defs \
        -f h3_core/filelists/h3_core_rtl.f \
        h3_core/tb/tb_h3_firmware_uart_packet.v \
        -top tb_h3_firmware_uart_packet \
        -l "$activity_dir/xrun_power_$profile.log"
    if ($status != 0 || ! -s "$activity_dir/h3_power_$profile.vcd") then
        echo "ERROR: $profile activity generation failed"
        exit 2
    endif
    echo "[H3] $profile VCD: $activity_dir/h3_power_$profile.vcd"
end
