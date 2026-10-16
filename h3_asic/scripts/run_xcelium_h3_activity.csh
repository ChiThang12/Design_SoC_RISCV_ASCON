#!/bin/csh -f
# Produce an h3_soc_top workload VCD for Joules screening.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set activity_dir = "$project_root/h3_asic/work/xrun_activity"

if (! -x "$xrun_bin") then
    echo "ERROR: Xcelium xrun is not executable: $xrun_bin"
    exit 2
endif
if (! -e "$project_root/h3_core/filelists/h3_core_rtl.f") then
    echo "ERROR: canonical RTL filelist is missing"
    exit 2
endif

mkdir -p "$activity_dir"
cd "$project_root"
rm -f "$activity_dir/h3_soc_top_activity.vcd"

"$xrun_bin" -64bit -sv -access +rwc \
    -define H3_POWER_DUMP \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_h3_firmware_kat.v \
    -top tb_h3_firmware_kat \
    -l "$activity_dir/xrun_rtl_activity.log"

if ($status != 0) then
    echo "ERROR: Xcelium simulation failed; inspect $activity_dir/xrun_rtl_activity.log"
    exit $status
endif
if (! -s "$activity_dir/h3_soc_top_activity.vcd") then
    echo "ERROR: simulation finished without a VCD"
    exit 2
endif

echo "[H3] Activity VCD: $activity_dir/h3_soc_top_activity.vcd"
grep '\$scope' "$activity_dir/h3_soc_top_activity.vcd" | head -20
