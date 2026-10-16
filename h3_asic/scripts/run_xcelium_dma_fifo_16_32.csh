#!/bin/csh -f
# Functional and throughput stress gate for the FIFO-size candidate (64/32).
# This does not generate a Joules VCD and does not invoke Genus.
source ~/.tool_setup.csh
set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set log_dir = "$project_root/h3_asic/work/xrun_dma_fifo_64_32"
mkdir -p "$log_dir"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc -define H3_ASIC_FIFO_64_32 \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_ascon_dma_pipeline_tput.v \
    -top tb_ascon_dma_pipeline_tput \
    -l "$log_dir/xrun_dma_fifo_64_32.log"
exit $status
