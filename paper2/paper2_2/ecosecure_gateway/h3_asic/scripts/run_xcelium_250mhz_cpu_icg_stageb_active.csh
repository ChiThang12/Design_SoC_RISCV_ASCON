#!/bin/csh -f
# Functional/activity gate for the accepted 250-MHz CPU-ICG Stage-B candidate.
# Xcelium only; this script never invokes Genus.
source ~/.tool_setup.csh

set project_root = "/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705"
set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
set work_dir = "$project_root/h3_asic/work/xrun_250mhz_cpu_icg_stageb"
set vcd = "$work_dir/h3_dma_active_1024_250mhz_cpu_icg_stageb.vcd"
set power_vcd = "$work_dir/h3_dma_active_1024_250mhz_cpu_icg_stageb.power.vcd"

mkdir -p "$work_dir"
rm -f "$vcd" "$power_vcd"
cd "$project_root"
"$xrun_bin" -64bit -sv -access +rwc \
    -define H3_ENABLE_CPU_WFI_ICG \
    -define H3_DMA_ACTIVE_DUMP \
    -define H3_TARGET_250MHZ_ACTIVITY \
    -define H3_CPU_ICG_STAGEB_ACTIVITY \
    -f h3_core/filelists/h3_core_rtl.f \
    h3_core/tb/tb_h3_firmware_dma_packet.v \
    -top tb_h3_firmware_dma_packet \
    -xmlibdirname "$work_dir/xcelium.d" \
    -l "$work_dir/xrun.log"
if ($status != 0 || ! -s "$vcd") then
    echo "ERROR: CPU-ICG active-DMA Xcelium/VCD gate failed"
    exit 2
endif
grep 'H3_DMA_ACTIVE_WINDOW' "$work_dir/xrun.log"
grep '\[PASS\] firmware DMA UART 1024 B' "$work_dir/xrun.log"
if ($status != 0) then
    echo "ERROR: CPU-ICG active-DMA PASS marker missing"
    exit 2
endif

awk '{ print } /^\$dumpoff/ { in_dumpoff=1 } in_dumpoff && /^\$end/ { exit }' \
    "$vcd" > "$power_vcd"
if ($status != 0 || ! -s "$power_vcd") then
    echo "ERROR: failed to create CPU-ICG active-DMA power VCD"
    exit 2
endif
set first_time = `grep '^#' "$power_vcd" | head -1`
set last_time = `grep '^#' "$power_vcd" | tail -1`
echo "H3_250MHZ_CPU_ICG_STAGEB_WINDOW first=$first_time last=$last_time"
echo "H3_250MHZ_CPU_ICG_STAGEB_XCELIUM_PASS VCD=$power_vcd"
exit 0
