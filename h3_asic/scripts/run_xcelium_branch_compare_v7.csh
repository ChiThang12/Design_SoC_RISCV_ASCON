#!/bin/csh -f
# Directed CPU gate for the v7 branch-comparator fast path. Xcelium only.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set run_dir = "$project_root/h3_asic/work/xrun_branch_compare_v7"
set log = "$run_dir/xrun.log"

mkdir -p "$run_dir"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_asic/tests/tb_cpu_branch_compare_v7.v \
    -top tb_cpu_branch_compare_v7 \
    -xmlibdirname "$run_dir/xcelium.d" \
    -l "$log"
if ($status != 0) then
    echo "ERROR: v7 branch compare Xcelium failed; see $log"
    exit 2
endif
grep -F "[PASS] v7 branch compare: 13/13" "$log" >& /dev/null
if ($status != 0) then
    echo "ERROR: v7 branch compare PASS marker missing; see $log"
    exit 2
endif
echo "H3_BRANCH_COMPARE_V7_XCELIUM_PASS LOG=$log"
exit 0
