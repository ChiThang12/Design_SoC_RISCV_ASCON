#!/bin/csh -f
# Directed ATU/DMA protocol regression for the v6 source-address snapshot.
# Xcelium only; this script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_atu_snapshot_v6_directed"
set log = "$work_dir/xrun.log"

mkdir -p "$work_dir"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_ascon_dma.v \
    -top tb_ascon_dma \
    -xmlibdirname "$work_dir/xcelium.d" \
    -l "$log"
if ($status != 0) then
    echo "ERROR: ATU-snapshot v6 directed regression failed"
    exit 2
endif

grep -F "PASS : 76" "$log" >& /dev/null
if ($status != 0) then
    echo "ERROR: ATU-snapshot v6 76/76 PASS marker missing"
    exit 2
endif
grep -F "FAIL : 0" "$log" >& /dev/null
if ($status != 0) then
    echo "ERROR: ATU-snapshot v6 FAIL=0 marker missing"
    exit 2
endif

echo "H3_ATU_SNAPSHOT_V6_DIRECTED_PASS LOG=$log"
exit 0
