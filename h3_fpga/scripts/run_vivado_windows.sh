#!/usr/bin/env bash
# Synchronize the FPGA-relevant current RTL to the Windows mirror and run a
# clean, isolated PYNQ-Z2 implementation using Vivado on Windows.
set -euo pipefail

repo_root="$(cd "$(dirname "$0")/../.." && pwd)"
win_root="${H3_WINDOWS_ROOT:-/mnt/d/PRJ_SoC/fpga_soc_v2}"
vivado_bat="${H3_VIVADO_BAT:-/mnt/e/Xilinx/xilinx/Vivado/2021.2/bin/vivado.bat}"
vivado_settings_bat="${H3_VIVADO_SETTINGS_BAT:-/mnt/e/Xilinx/xilinx/Vivado/2021.2/settings64.bat}"
target="${H3_TARGET:-bringup_20}"
jobs="${H3_BUILD_JOBS:-8}"
cpu_icg="${H3_CPU_ICG_ENABLE:-1}"
run_id="${H3_RUN_ID:-fpga_bringup_$(date +%Y%m%d_%H%M%S)_20mhz_cpuicg_stageb}"

case "$target" in perf_100|perf_125|perf_150|perf_166|perf_200|bringup_75|bringup_625|bringup_25|bringup_20) ;; *)
    echo "ERROR: unsupported H3_TARGET '$target'" >&2; exit 2 ;; esac
case "$cpu_icg" in 0|1) ;; *)
    echo "ERROR: H3_CPU_ICG_ENABLE must be 0 or 1" >&2; exit 2 ;; esac
test -x "$vivado_bat" || { echo "ERROR: Vivado batch launcher missing: $vivado_bat" >&2; exit 2; }
test -f "$vivado_settings_bat" || { echo "ERROR: Vivado settings script missing: $vivado_settings_bat" >&2; exit 2; }
test -d "$win_root" || { echo "ERROR: Windows mirror missing: $win_root" >&2; exit 2; }

cd "$repo_root"
bash h3_fpga/scripts/preflight.sh

# Copy only the build inputs.  Existing projects and previous immutable report
# directories in the Windows mirror remain untouched.
rsync -a h3_core/rtl/ "$win_root/h3_core/rtl/"
rsync -a h3_core/filelists/h3_core_rtl.f "$win_root/h3_core/filelists/"
rsync -a h3_fpga/rtl/ "$win_root/h3_fpga/rtl/"
rsync -a h3_fpga/constraints/ "$win_root/h3_fpga/constraints/"
rsync -a h3_fpga/scripts/ "$win_root/h3_fpga/scripts/"
rsync -a h3_fpga/README.md h3_fpga/BOARD_BRINGUP.md h3_fpga/MEASUREMENT_PLAN.md "$win_root/h3_fpga/"
rsync -a h3_fw/ "$win_root/h3_fw/"

win_root_dos="$(wslpath -w "$win_root")"
build_bat_dos="${win_root_dos}\\h3_fpga\\scripts\\build_pynq_z2_windows.bat"

echo "[H3] Windows mirror: $win_root_dos"
echo "[H3] Vivado run: $run_id (target=$target, cpu_icg=$cpu_icg, jobs=$jobs)"
# The batch file changes onto D: itself.  This avoids CMD's unsupported UNC
# working-directory fallback and keeps the complete Vivado environment setup
# inside native Windows rather than inside a fragile command-string chain.
cmd.exe /d /c "call ${build_bat_dos} ${target} ${jobs} ${cpu_icg} ${run_id}"

# Bring only this immutable result back into the WSL source tree for review.
mkdir -p "$repo_root/h3_fpga/reports/$run_id"
rsync -a "$win_root/h3_fpga/reports/$run_id/" "$repo_root/h3_fpga/reports/$run_id/"
echo "[H3] Synced reports: $repo_root/h3_fpga/reports/$run_id"
