#!/bin/csh -f
# Deep DMA hierarchy profile for the newest completed v8 Genus run.
# This script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set run_dir = `find "$project_root/h3_asic/work/runs" -maxdepth 1 -type d -name 'h3_250mhz_dma_sram_fifo_v8_*' -print | sort | tail -1`
set activity = "$project_root/h3_asic/work/xrun_250mhz_dma_sram_fifo_v8/h3_dma_active_1024_250mhz_dma_sram_fifo_v8.power.vcd"
if ("$run_dir" == "") then
    echo "ERROR: no DMA SRAM-FIFO v8 run directory found"
    exit 2
endif
set db = "$run_dir/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"
set out = "$run_dir/joules_dma_deep/h3_dma_active_1024_250mhz_dma_sram_fifo_v8"

if (! -s "$db" || ! -s "$activity") then
    echo "ERROR: v8 database or active-DMA VCD is missing"
    exit 2
endif

mkdir -p "$out"
setenv H3_JOULES_DB "$db"
setenv H3_ACTIVITY_FILE "$activity"
setenv H3_ACTIVITY_FORMAT vcd
setenv H3_ACTIVITY_SCOPE /tb_h3_firmware_dma_packet/dut
setenv H3_JOULES_OUT "$out"

/root/cadence/installs/DDIEXPORT23/JSTUDIO231/bin/joules \
    -files "$project_root/h3_asic/scripts/run_joules_dma_deep.tcl" \
    -log "$out/joules.log"
if ($status != 0) then
    echo "ERROR: v8 deep Joules analysis failed"
    exit 2
endif
echo "H3_250MHZ_DMA_SRAM_FIFO_V8_DEEP_JOULES_PASS OUT=$out"
exit 0
