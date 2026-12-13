# EcoSecure Gateway FPGA: PYNQ-Z2

Internal RTL/package codename: `H3`.

Run from `paper2/paper2_2/ecosecure_gateway/` with Vivado on `PATH`:

```bash
H3_BUILD_JOBS=10 H3_TARGET=bringup_20 vivado -mode batch -source h3_fpga/scripts/build_pynq_z2.tcl
```

## Verified Windows/WSL build paths

The Phase-1 FPGA build environment was checked on 2026-10-25. The project
mirror and Vivado 2021.2 batch entry points exist at the following paths, and
the batch launcher successfully reports `Vivado v2021.2` when started from
the D: mirror.

| Purpose | Windows path | WSL path |
| --- | --- | --- |
| FPGA project mirror | `D:\PRJ_SoC\fpga_soc_v2` | `/mnt/d/PRJ_SoC/fpga_soc_v2` |
| Xilinx installation root | `E:\Xilinx\xilinx` | `/mnt/e/Xilinx/xilinx` |
| Vivado launcher | `E:\Xilinx\xilinx\Vivado\2021.2\bin\vivado.bat` | `/mnt/e/Xilinx/xilinx/Vivado/2021.2/bin/vivado.bat` |
| Vivado settings script | `E:\Xilinx\xilinx\Vivado\2021.2\settings64.bat` | `/mnt/e/Xilinx/xilinx/Vivado/2021.2/settings64.bat` |

`scripts/run_vivado_windows.sh` uses these as its defaults.  From WSL, launch
the first reproducible CPU-ICG board build with 12 jobs as follows:

```bash
H3_RUN_ID=fpga_bringup_20261025_20mhz_cpuicg_stageb \
H3_TARGET=bringup_20 H3_BUILD_JOBS=12 H3_CPU_ICG_ENABLE=1 \
bash h3_fpga/scripts/run_vivado_windows.sh
```

The launcher runs preflight, synchronizes only build inputs to the D: mirror,
creates an isolated Vivado project, and copies the named report directory back
to this source tree.  Do not use a completed run as board evidence until its
timing/DRC reports and physical PYNQ-Z2 regression are both recorded.
The launcher also maps the legacy `G:\xilinx` path expected by the installed
settings script to `E:\Xilinx`; do not call `settings64.bat` directly from a
WSL UNC working directory.

Before invoking Vivado, run the tool-independent preflight:

```bash
bash h3_fpga/scripts/preflight.sh
```

It rebuilds firmware, verifies the secure UART packet path, elaborates the
physical top using simulation-only Xilinx primitive stubs, and prints a host
request frame. It does not replace Vivado timing, power, or bitstream checks.

The script creates `h3_fpga/vivado_project/`, writes implementation reports to
`h3_fpga/reports/`, rejects negative setup/hold slack and DRC errors, and
copies the timing-clean bitstream plus the exact firmware/XDC inputs to:

```text
h3_fpga/reports/<run-id>/ecosecure_gateway_pynq_z2.bit
```

`H3_TARGET=bringup_20` is the accepted functional-board profile.
`H3_TARGET=bringup_625` is a conservative 62.5 MHz smoke-test profile.
`H3_TARGET=perf_100` remains the 100 MHz performance target. The closure
profiles `perf_125`, `perf_130`, `perf_150`, `perf_166`, and `perf_200` use target-specific
MMCM and generated-clock constraints. The canonical ASIC setting is four
ASCON rounds/cycle; the FPGA profiles use 2 rounds/cycle at 125 MHz and 1
round/cycle from 130 to 200 MHz to reduce the routed permutation critical
path. The release target is 150 MHz; 166/200 MHz remain research profiles and
are not board-approved merely because bitgen completes. See
`../docs/11_FPGA_200MHZ_CLOSURE.md`.

To characterize the complete ladder on native Windows Vivado:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\h3_fpga\scripts\run_fmax_sweep_windows.ps1 -Jobs 12 -CpuIcg 1
```

Each run must have non-negative setup/hold slack and zero
`REQP-1839`/`REQP-1840` inferred-BRAM async-control violations. The build flow
rejects an artifact that misses either condition.

The default board build sets `ENABLE_CPU_WFI_ICG=1`, matching the accepted
ASIC CPU-ICG Stage-B WFI/quiesce/wake behaviour. It deliberately uses the
portable latch-based RTL ICG model; FPGA must not define `ASIC_SRAM_MACRO` or
instantiate ASIC SRAM/ICG cells. Set `H3_CPU_ICG_ENABLE=0` only to produce a
matched ungated diagnostic reference.

## Board Ports

| Function | PYNQ-Z2 pin | Connector/wiring |
| --- | --- | --- |
| 125 MHz clock | H16 | On-board oscillator |
| Sensor/MCU UART TX -> FPGA RX | W13 | PMOD JB pin 10, 3.3 V |
| FPGA TX -> laptop USB-UART RX | W18 | PMOD JA pin 9, 3.3 V |
| `busy`, `done`, `tag_fail`, `context_id` | W14, Y14, T11, T10 | PMOD JB pins 1-4 |
| lock, busy, done, tag-fail LEDs | R14, P14, N16, M14 | LD0-LD3 |
| SW0, SW1 | M20, M19 | run/reset arm, reserved |
| BTN0 | D19 | momentary reset |

All external devices must share ground with the PYNQ-Z2. The development
USB-UART adapter may connect its TX to W13 and RX to W18; in deployment W13 is
driven by a sensor/MCU aggregator and W18 is connected to the laptop/server.
Use 3.3 V TTL only, share GND, and leave adapter VCC disconnected.

`sensor_uart_rx` is asynchronous and the UART receiver synchronizes it. Do
not connect 5 V UART logic to either PMOD header.
