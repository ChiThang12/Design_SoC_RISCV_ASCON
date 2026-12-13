# PYNQ-Z2 Completion Phases

This runbook keeps the established 20 MHz functional demo separate from new
RTL, DMA, power, and timing work. Do not replace the known-good bitstream
until a later phase passes its own implementation and board gate.

## Phase 0 — Preserve the functional baseline

Use `fpga_bringup_20261012_20mhz_uartpoll_14jobs` only for the current
functional UART demonstration. It is board-proven for boot, two contexts,
encrypt/decrypt, CRC handling, and fail-closed tampered decrypt. It is not a
CPU-ICG/WFI, DMA-board, 100 MHz, or power-measurement artifact.

## Phase 1 — Tool and path gate

The verified WSL2 paths are documented in [README.md](README.md). Confirm
that Vivado reports version 2021.2 before any implementation run. The Windows
Vivado settings require a temporary `G:` mapping; the supplied launchers
create it automatically.

## Phase 2 — Current-source preflight

Run from the repository root:

```bash
bash h3_fpga/scripts/preflight.sh
```

This rebuilds firmware and runs the UART packet regression plus PYNQ physical
top elaboration. A PASS here is not a Vivado implementation or board result.

## Phase 3 — Rebuild 20 MHz CPU-ICG image

Use 12 jobs and an immutable run ID:

```bash
H3_RUN_ID=fpga_bringup_20261025_20mhz_cpuicg_stageb \
H3_TARGET=bringup_20 H3_BUILD_JOBS=12 H3_CPU_ICG_ENABLE=1 \
bash h3_fpga/scripts/run_vivado_windows.sh
```

Pass requires bitstream generation, WNS/WHS non-negative, zero DRC errors,
and a complete report directory. Archive the bitstream, firmware hex, XDC,
provenance, timing, utilization, DRC, and implementation-power reports.

## Phase 4 — Board functional/WFI gate

Program the Phase-3 artifact, verify `HELLO KAT PASS`, then run encrypt,
decrypt, context-0/1, tampered decrypt, and the 100-request idle-gap test.
Only this newly built artifact may claim CPU-ICG/WFI behavior on PYNQ-Z2.

## Phase 5 — DMA board gate

After Phase 4 passes, run 1 KiB then 8 KiB encrypt, valid decrypt, and
tampered decrypt. Record UART elapsed time separately from DMA/core cycles.
No accelerator-throughput claim comes from UART transfer time.

## Phase 6 — Frequency and power work

Advance in this order: `bringup_25`, `bringup_625`, `bringup_75`, then
`perf_100`. Each level requires implementation timing and the Phase-4
functional regression. Workload-derived SAIF/VCD plus external board-current
measurement remain separate from vectorless Vivado estimates.
