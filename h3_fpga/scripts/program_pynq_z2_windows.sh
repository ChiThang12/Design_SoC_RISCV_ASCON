#!/usr/bin/env bash
# Program a PYNQ-Z2 through the Windows Vivado Hardware Manager from WSL2.
# This script intentionally programs only when the user invokes it.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
win_root="${H3_WINDOWS_ROOT:-/mnt/d/PRJ_SoC/fpga_soc_v2}"
vivado_bat="${H3_VIVADO_BAT:-/mnt/e/Xilinx/xilinx/Vivado/2021.2/bin/vivado.bat}"
vivado_settings_bat="${H3_VIVADO_SETTINGS_BAT:-/mnt/e/Xilinx/xilinx/Vivado/2021.2/settings64.bat}"
default_rel="h3_fpga/reports/fpga_bringup_20261012_20mhz_uartpoll_14jobs/ecosecure_gateway_pynq_z2.bit"
bitstream="${H3_BITSTREAM:-$repo_root/$default_rel}"
device_pattern="${H3_HW_DEVICE:-xc7z020*}"

test -f "$bitstream" || { echo "ERROR: bitstream not found: $bitstream" >&2; exit 2; }
test -x "$vivado_bat" || { echo "ERROR: Vivado launcher missing: $vivado_bat" >&2; exit 2; }
test -f "$vivado_settings_bat" || { echo "ERROR: Vivado settings script missing: $vivado_settings_bat" >&2; exit 2; }
test -d "$win_root" || { echo "ERROR: Windows project mirror missing: $win_root" >&2; exit 2; }

# Native Windows Vivado cannot read an arbitrary /home/... path. Copy the
# requested bitstream and Tcl helper into the known D: mirror first.
mirror_input_dir="$win_root/h3_fpga/program_inputs"
mkdir -p "$mirror_input_dir"
rsync -a "$repo_root/h3_fpga/scripts/program_pynq_z2.tcl" "$win_root/h3_fpga/scripts/"
rsync -a "$repo_root/h3_fpga/scripts/program_pynq_z2_windows.bat" "$win_root/h3_fpga/scripts/"
rsync -a "$bitstream" "$mirror_input_dir/ecosecure_gateway_pynq_z2.bit"

win_root_dos="$(wslpath -w "$win_root")"
bitstream_dos="${win_root_dos}\\h3_fpga\\program_inputs\\ecosecure_gateway_pynq_z2.bit"
program_bat_dos="${win_root_dos}\\h3_fpga\\scripts\\program_pynq_z2_windows.bat"

# Keep all cmd.exe metacharacters inside a .bat file on D:. Passing a compound
# `&`/`&&` chain through WSL2 can make cmd.exe silently discard its tail.
vivado_bat_dos="$(wslpath -w "$vivado_bat")"
vivado_settings_bat_dos="$(wslpath -w "$vivado_settings_bat")"

echo "[H3] Programming $bitstream"
echo "[H3] Target pattern: $device_pattern"
mode="program"
if [[ "${H3_VIVADO_DRY_RUN:-0}" == "1" ]]; then
    mode="dry-run"
fi
cmd.exe /d /c "call ${program_bat_dos} ${bitstream_dos} ${device_pattern} ${mode}"
