#!/bin/csh -f
# Generate a full-SoC VCD covering only the first active 1-KiB DMA encryption.
# This runs Xcelium only; it never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_dma_active"
set vcd = "$work_dir/h3_dma_active_1024.vcd"
set power_vcd = "$work_dir/h3_dma_active_1024.power.vcd"

mkdir -p "$work_dir"
rm -f "$vcd" "$power_vcd"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc -define H3_DMA_ACTIVE_DUMP \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_h3_firmware_dma_packet.v \
    -top tb_h3_firmware_dma_packet \
    -l "$work_dir/xrun_dma_active_1024.log"
if ($status != 0 || ! -s "$vcd") then
    echo "ERROR: active DMA Xcelium/VCD gate failed"
    exit 2
endif
grep 'H3_DMA_ACTIVE_WINDOW' "$work_dir/xrun_dma_active_1024.log"
grep '\[PASS\] firmware DMA UART 1024 B' "$work_dir/xrun_dma_active_1024.log"
if ($status != 0) then
    echo "ERROR: DMA functional PASS marker missing"
    exit 2
endif

# Xcelium emits one final timestamp when the complete functional test exits,
# even though waveform dumping stopped after the first encryption.  Retain
# the VCD through the $dumpoff block so Joules sees only the active DMA window.
awk '{ print } /^\$dumpoff/ { in_dumpoff=1 } in_dumpoff && /^\$end/ { exit }' \
    "$vcd" > "$power_vcd"
if ($status != 0 || ! -s "$power_vcd") then
    echo "ERROR: failed to create active-window power VCD"
    exit 2
endif
set first_time = `grep '^#' "$power_vcd" | head -1`
set last_time = `grep '^#' "$power_vcd" | tail -1`
echo "H3_DMA_ACTIVE_POWER_WINDOW first=$first_time last=$last_time"
echo "H3_DMA_ACTIVE_XCELIUM_PASS VCD=$power_vcd"
