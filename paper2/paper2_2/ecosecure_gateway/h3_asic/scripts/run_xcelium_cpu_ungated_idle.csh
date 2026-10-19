#!/bin/csh -f
# Matched full-SoC idle activity with CPU ICG feature disabled.
# Xcelium only: this script deliberately never invokes Genus or Joules.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_cpu_ungated_idle"
set activity_dir = "$project_root/h3_asic/work/xrun_activity"
set vcd = "$activity_dir/h3_cpu_ungated_idle.vcd"

mkdir -p "$work_dir" "$activity_dir"
rm -f "$vcd"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc \
    -define H3_POWER_PROFILE_ONLY \
    -define H3_POWER_DUMP \
    -define H3_UNGATED_IDLE_ONLY \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_h3_firmware_uart_packet.v \
    -top tb_h3_firmware_uart_packet \
    -xmlibdirname "$work_dir/xcelium.d" \
    -l "$work_dir/xrun_cpu_ungated_idle.log"
if ($status != 0 || ! -s "$vcd") then
    echo "ERROR: CPU ungated-idle VCD generation failed"
    exit 2
endif
grep -F "[PASS] CPU ungated idle-reference power profile" "$work_dir/xrun_cpu_ungated_idle.log" >& /dev/null
if ($status != 0) then
    echo "ERROR: CPU ungated-idle PASS marker missing"
    exit 2
endif
set first_time = `grep '^#' "$vcd" | head -1`
set last_time = `grep '^#' "$vcd" | tail -1`
echo "H3_CPU_UNGATED_IDLE_XCELIUM_PASS VCD=$vcd first=$first_time last=$last_time"
exit 0
