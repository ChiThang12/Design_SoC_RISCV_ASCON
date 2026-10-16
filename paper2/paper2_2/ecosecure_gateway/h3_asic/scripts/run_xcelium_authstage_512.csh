#!/bin/csh -f
# Functional gate for the auth-stage MEM2_512X32 mapping.  No VCD and no Genus.
source ~/.tool_setup.csh
set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set log_dir = "$project_root/h3_asic/work/xrun_authstage_512"
mkdir -p "$log_dir"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc -define ASIC_SRAM_MACRO \
    h3_asic/tests/sram_macro_models.v \
    h3_core/rtl/h3_sram_macros.v \
    h3_core/rtl/h3_auth_stage_sram.v \
    h3_asic/tests/tb_h3_auth_stage_sram.v \
    -top tb_h3_auth_stage_sram \
    -l "$log_dir/xrun_authstage_512.log"
exit $status
