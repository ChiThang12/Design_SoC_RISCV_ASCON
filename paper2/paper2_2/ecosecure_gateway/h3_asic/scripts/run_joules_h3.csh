#!/bin/csh -f
# Usage:
#   setenv H3_RUN_DIR /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705/h3_asic/work/runs/h3_syn_20261013_202839
#   setenv H3_ACTIVITY_FILE /absolute/path/eco_idle.saif
#   setenv H3_ACTIVITY_FORMAT saif
#   setenv H3_ACTIVITY_SCOPE /tb_name/dut
#   Voltage/PVT come from the Liberty views embedded in the Genus database.
#   ./h3_asic/scripts/run_joules_h3.csh

if (! $?H3_RUN_DIR) then
    echo "ERROR: setenv H3_RUN_DIR to one preserved Genus run"
    exit 2
endif
if (! $?H3_ACTIVITY_FILE) then
    echo "ERROR: setenv H3_ACTIVITY_FILE to a real matched SAIF/VCD"
    exit 2
endif
if ("$H3_ACTIVITY_FILE" =~ /duong/dan/* || "$H3_ACTIVITY_FILE" =~ /duong/*) then
    echo "ERROR: H3_ACTIVITY_FILE is still the example placeholder; set a real SAIF/VCD path"
    exit 2
endif
if (! -e "$H3_ACTIVITY_FILE") then
    echo "ERROR: activity file does not exist: $H3_ACTIVITY_FILE"
    exit 2
endif
if (! $?H3_ACTIVITY_FORMAT) setenv H3_ACTIVITY_FORMAT saif
if (! $?H3_ACTIVITY_SCOPE) then
    echo "ERROR: setenv H3_ACTIVITY_SCOPE to the actual VCD DUT hierarchy"
    echo "       Example: /tb_h3_firmware_dma_packet/dut"
    exit 2
endif
if (! $?H3_VOLTAGE)         setenv H3_VOLTAGE embedded_in_genus_db
if (! $?H3_PVT)             setenv H3_PVT embedded_in_genus_db

set db = "$H3_RUN_DIR/outputs_synth/h3_soc_top.db"
if (! -e "$db") set db = "$H3_RUN_DIR/h3_soc_top.db"
if (! -e "$db") set db = "$H3_RUN_DIR/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db"
if (! -e "$db") then
    echo "ERROR: no Genus/Innovus DB found under $H3_RUN_DIR"
    exit 2
endif

set activity_base = "$H3_ACTIVITY_FILE:t"
set out = "$H3_RUN_DIR/joules/$activity_base"
mkdir -p "$out"
setenv H3_JOULES_DB "$db"
setenv H3_JOULES_OUT "$out"

echo "[H3] Joules database: $H3_JOULES_DB"
echo "[H3] Activity:        $H3_ACTIVITY_FILE ($H3_ACTIVITY_FORMAT)"
echo "[H3] Output:          $H3_JOULES_OUT"
set joules_bin = "/root/cadence/installs/DDIEXPORT23/JSTUDIO231/bin/joules"
if (! -x "$joules_bin") then
    echo "ERROR: Joules binary not executable: $joules_bin"
    exit 2
endif
"$joules_bin" -files "$cwd/h3_asic/scripts/run_joules_h3.tcl" -log "$out/joules.log"
