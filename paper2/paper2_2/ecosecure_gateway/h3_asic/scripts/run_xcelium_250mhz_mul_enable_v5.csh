#!/bin/csh -f
# Functional/activity gate for the multiplier-enable v5 candidate.
# Xcelium only; this script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_250mhz_mul_enable_v5"
set vcd = "$work_dir/h3_dma_active_1024_250mhz_mul_enable_v5.vcd"
set power_vcd = "$work_dir/h3_dma_active_1024_250mhz_mul_enable_v5.power.vcd"

mkdir -p "$work_dir"
rm -f "$vcd" "$power_vcd"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc \
    -define H3_DMA_ACTIVE_DUMP -define H3_TARGET_250MHZ_ACTIVITY \
    -define H3_MUL_ENABLE_V5_ACTIVITY \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_h3_firmware_dma_packet.v \
    -top tb_h3_firmware_dma_packet \
    -xmlibdirname "$work_dir/xcelium.d" \
    -l "$work_dir/xrun_250mhz_mul_enable_v5.log"
if ($status != 0 || ! -s "$vcd") then
    echo "ERROR: multiplier-enable v5 Xcelium/VCD gate failed"
    exit 2
endif

grep 'H3_DMA_ACTIVE_WINDOW' "$work_dir/xrun_250mhz_mul_enable_v5.log"
grep '\[PASS\] firmware DMA UART 1024 B' "$work_dir/xrun_250mhz_mul_enable_v5.log"
if ($status != 0) then
    echo "ERROR: multiplier-enable v5 DMA PASS marker missing"
    exit 2
endif

awk '{ print } /^\$dumpoff/ { in_dumpoff=1 } in_dumpoff && /^\$end/ { exit }' \
    "$vcd" > "$power_vcd"
if ($status != 0 || ! -s "$power_vcd") then
    echo "ERROR: failed to create multiplier-enable v5 power VCD"
    exit 2
endif
set first_time = `grep '^#' "$power_vcd" | head -1`
set last_time = `grep '^#' "$power_vcd" | tail -1`
echo "H3_250MHZ_MUL_ENABLE_V5_WINDOW first=$first_time last=$last_time"
echo "H3_250MHZ_MUL_ENABLE_V5_XCELIUM_PASS VCD=$power_vcd"
exit 0
