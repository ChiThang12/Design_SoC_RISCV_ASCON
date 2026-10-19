#!/bin/csh -f
# Matched active-DMA Joules screen for the accepted CPU-ICG Stage-B DB.
# Joules only; this script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = "$project_root/h3_asic/work/runs/h3_250mhz_cpu_icg_stageb_20261017_081231"
set activity = "$project_root/h3_asic/work/xrun_250mhz_cpu_icg_stageb/h3_dma_active_1024_250mhz_cpu_icg_stageb.power.vcd"

if (! -s "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db") then
    echo "ERROR: matching CPU-ICG Stage-B Genus database is missing"
    exit 2
endif
if (! -s "$activity") then
    echo "ERROR: matching CPU-ICG active-DMA VCD is missing"
    exit 2
endif

setenv H3_RUN_DIR "$run_dir"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_dma_packet/dut
setenv H3_VOLTAGE embedded_in_genus_db
setenv H3_PVT embedded_in_genus_db

cd "$project_root"
csh h3_asic/scripts/run_joules_h3.csh
if ($status != 0) then
    echo "ERROR: CPU-ICG active-DMA Joules analysis failed"
    exit 2
endif
echo "H3_250MHZ_CPU_ICG_STAGEB_ACTIVE_JOULES_PASS OUT=$H3_RUN_DIR/joules/$activity:t"
exit 0
