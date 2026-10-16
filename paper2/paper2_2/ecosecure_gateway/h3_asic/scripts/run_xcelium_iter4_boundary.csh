#!/bin/csh -f
# NIST boundary-vector gate for the four-round iterative 200-MHz candidate.
# Xcelium only; this script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_iter4_boundary"

mkdir -p "$work_dir"
cd "$project_root"
"$xrun_bin" -64bit -sv -define H3_ITER4 \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_ascon_core_nist_boundary.v \
    -top tb_ascon_core_nist_boundary \
    -l "$work_dir/xrun_iter4_boundary.log"
if ($status != 0) then
    echo "ERROR: iterative-four-round NIST boundary regression failed"
    exit 2
endif

grep '=== NIST boundary regression:' "$work_dir/xrun_iter4_boundary.log"
if ($status != 0) then
    echo "ERROR: NIST boundary summary missing"
    exit 2
endif
echo "H3_ITER4_BOUNDARY_PASS"
exit 0
