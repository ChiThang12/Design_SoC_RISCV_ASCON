#!/bin/csh -f
# Full-SoC functional/activity gate for the cache-prune candidate. No Genus.
# The TB creates its fixed-window VCD in xrun_activity; preserve each result
# under a candidate-specific directory immediately after the run.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_cache_prune"
set dump_dir = "$project_root/h3_asic/work/xrun_activity"

mkdir -p "$work_dir" "$dump_dir"
cd "$project_root"
foreach profile (eco perf)
    set dump = "$dump_dir/h3_power_$profile.vcd"
    set saved = "$work_dir/h3_cache_prune_$profile.vcd"
    rm -f "$dump" "$saved"
    set defs = "-define H3_POWER_DUMP -define H3_POWER_PROFILE_ONLY"
    if ("$profile" == "perf") set defs = "$defs -define H3_POWER_PROFILE_PERF"
    "$xrun_bin" -64bit -sv -access +rwc $defs \
        -f h3_core/filelists/h3_core_rtl.f \
        h3_core/tb/tb_h3_firmware_uart_packet.v \
        -top tb_h3_firmware_uart_packet \
        -l "$work_dir/xrun_cache_prune_$profile.log"
    if ($status != 0 || ! -s "$dump") then
        echo "ERROR: cache-prune $profile Xcelium/activity gate failed"
        exit 2
    endif
    mv "$dump" "$saved"
    echo "[H3] cache-prune $profile VCD: $saved"
end
echo "H3_CACHE_PRUNE_XCELIUM_PASS"
