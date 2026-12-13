# FPGA CPU-ICG Stage-B bring-up — run status

## Intended implementation

| Item | Value |
| --- | --- |
| Run ID | `fpga_bringup_20261021_20mhz_cpuicg_stageb` |
| Board/device | PYNQ-Z2 / `xc7z020clg400-1` |
| Clock profile | `bringup_20` / 20 MHz |
| SoC mode | Canonical CPU-ICG Stage B, `ENABLE_CPU_WFI_ICG=1` |
| ICG implementation | Portable latch RTL model; no `ASIC_SRAM_MACRO` define |
| ASIC reference | `h3_250mhz_cpu_icg_stageb_20261017_081231` |

## Completed checks

- Current RTL, firmware and FPGA collateral were synchronized to
  `D:\PRJ_SoC\fpga_soc_v2` without overwriting prior Vivado projects/runs.
- `h3_fpga/scripts/preflight.sh` passes with `H3_ENABLE_CPU_WFI_ICG`:
  firmware build, UART encrypt/tamper/CRC/power-mode regression and PYNQ-Z2
  physical-top elaboration all pass.
- Server Xcelium pre-CDC regression `xrun_pre_cdc_20261021_143402` passes all
  19 groups, including `cpu_wfi_icg_stageb`, AON wake and standalone ICG.

## Vivado blocker

Vivado 2021.2 starts, then exits before reading the H3 Tcl with:

```text
couldn't load library "librdi_tcltasks.dll": invalid argument
ERROR: [Common 17-217] Failed to load feature 'core'.
```

The installed top-level `settings64.bat` still references a former
`G:\xilinx` installation, while the visible installation is at
`E:\Xilinx\xilinx`. A compatible `G:` mapping was checked and the DLL exists,
but the loader error remains. This is an installed-tool/runtime issue, not a
design compile, synthesis or implementation failure; no Vivado project,
report or bitstream was produced for this run.

## Rerun after Vivado repair

From the Linux project root:

```bash
H3_RUN_ID=fpga_bringup_20261021_20mhz_cpuicg_stageb \
H3_TARGET=bringup_20 H3_BUILD_JOBS=8 H3_CPU_ICG_ENABLE=1 \
bash h3_fpga/scripts/run_vivado_windows.sh
```

The launcher uses the confirmed installation at
`E:\Xilinx\xilinx\Vivado\2021.2\bin\vivado.bat`, creates an isolated project,
and returns the completed reports/bitstream to this directory.
