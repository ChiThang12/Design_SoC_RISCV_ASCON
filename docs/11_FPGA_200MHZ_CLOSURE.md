# FPGA 150 MHz Release / 200 MHz Research Closure Ledger

Last updated: 2026-10-25

This document governs the canonical `h3_core` SoC realization on PYNQ-Z2
(`xc7z020clg400-1`). The release objective is a timing-clean 150 MHz FPGA
artifact. It is not an ASIC timing claim. The 200 MHz Genus result is an ASIC
reference for the same iterative ASCON architecture; 166.667 MHz and 200 MHz
remain research targets and require their own fully routed Vivado artifacts
and board regressions before any FPGA claim is made.

## Implementation Contract

- The portable FPGA build does **not** define `ASIC_SRAM_MACRO`.
- DMEM and DMA FIFO memories infer RAMB36/RAMB18; small auth/cache memories
  infer LUTRAM.
- `FPGA_SYNC_RESET` is FPGA-only. It changes reset assertion to synchronous
  for registers that drive inferred RAMB address, enable, or write-enable
  controls. The ASIC/default branch is unchanged.
- Firmware is rebuilt into `h3_fw/build/h3_gateway.hex` before every build
  and embedded in instruction BRAM.
- A bitstream is publishable only with non-negative WNS/WHS, no DRC errors,
  and zero `REQP-1839`/`REQP-1840` violations. Bitgen alone is not release.

## Frequency Ladder

| Target | MMCM ratio from 125 MHz | UART divisor | Gate |
| --- | ---: | ---: | --- |
| 20 MHz | 6 / 37.5 | 174 | Baseline correctness |
| 62.5 MHz | 1 / 2 | 528 | Route/timing/memory DRC |
| 75 MHz | 3 / 5 | 651 | Route/timing/memory DRC |
| 100 MHz | 4 / 5 | 867 | 2 ASCON rounds/cycle; timing-clean FPGA release profile |
| 125 MHz | 1 / 1 | 1084 | 2 ASCON rounds/cycle; route/timing/memory DRC |
| 130 MHz | 26 / 25 | 1128 | 1 ASCON round/cycle; empirical high-frequency candidate |
| 150 MHz | 6 / 5 | 1301 | 1 ASCON round/cycle; **release candidate**, then board regression |
| 166.667 MHz | 4 / 3 | 1446 | 1 ASCON round/cycle; research only |
| 200 MHz | 8 / 5 | 1735 | 1 ASCON round/cycle; research only |

`h3_fpga/scripts/run_fmax_sweep_windows.ps1` creates independent projects and
reports for each target. It characterizes the design; it is not pass evidence.

The original ASIC configuration uses four ASCON rounds per cycle.  The routed
75 MHz FPGA result identifies that four-round permutation chain as the setup
critical path.  Therefore the PYNQ-Z2 physical top exposes
`ASCON_ROUNDS_PER_CYCLE`: high-frequency FPGA profiles reduce unrolling rather
than weaken a timing constraint. This increases accelerator latency, but it
does not alter the ASCON algorithm, the UART packet format, authentication
semantics, or the controller start/done interface. Every such profile must
pass the same firmware and board regression before release.

## Required Gates

1. Eliminate RAMB async-control violations before accepting the 20 MHz result.
2. Preserve routed timing/utilization reports for every frequency.
3. Optimize only from routed critical-path evidence. Any pipeline/architecture
   edit reruns firmware packet regression and the complete frequency ladder.
4. Program only the timing-clean 150 MHz release candidate. It must pass cold boot,
   context 0/1/3 encrypt, valid decrypt, tamper fail-closed, CRC rejection,
   and 100 repeated packets.

## Scope Boundary

The present physical top is deliberately PL-only and has no PS7 instance.
Vivado `ZPS7-1` is therefore recorded, not suppressed. It is separate from
the RAMB control gate. A DDR3/Ethernet product path needs PS7 + AXI HP and a
new board gate. UART is present control/functional transport, not bulk-data
throughput evidence.

## Current Ledger

| Run | Status | Evidence |
| --- | --- | --- |
| `phase0_fpga_safe_r2_20mhz_20261025` | Rejected | Timing passed; 18 RAMB async-control violations remained. |
| `phase0_fpga_safe_r3_20mhz_20261025` | Passed offline | WNS +25.534 ns, WHS +0.039 ns, REQP-1839/1840 = 0. It has not been programmed. |
| `fmax_closure_20261025_bringup_20` | Passed | WNS +25.534 ns, WHS +0.039 ns, memory DRC = 0. |
| `fmax_closure_20261025_bringup_625` | Passed | WNS +1.199 ns, WHS +0.044 ns, memory DRC = 0. |
| `fmax_closure_20261025_bringup_75` | Passed | WNS +0.089 ns, WHS +0.045 ns, memory DRC = 0. Critical path: four-round ASCON permutation. |
| `fmax_closure_20261025_perf_100` | Rejected | ASIC-equivalent 4-round/cycle build: WNS -1.264 ns, TNS -368.510 ns, WHS +0.017 ns. Bitgen completed but the flow rejected it. |
| `fpga_release_100mhz_2rpc` | Pending | FPGA release profile: 100 MHz, 2 ASCON rounds/cycle. Requires routed WNS/WHS >= 0 and zero REQP-1839/1840 before publishing bitstream. |
| `phase3b_20261025_perf_125` | Rejected | 2-round/cycle build: WNS -0.989 ns, TNS -615.850 ns, WHS +0.017 ns, memory DRC = 0. Worst path crosses CPU-gated to fabric clocking through the IMEM bridge. |
| `phase3c_20261025_perf_125_icg0` | Rejected | CPU ICG disabled, 2-round/cycle: WNS -0.989 ns, TNS -615.850 ns, WHS +0.017 ns, memory DRC = 0. Disabling the FPGA clock-gate alone does not improve the routed critical paths. |
| `phase3d_20261025_perf_125_imemrt` | Rejected | IMEM response retime: WNS -0.846 ns, TNS -391.229 ns, WHS +0.023 ns, memory DRC = 0. The CPU-to-IMEM path was removed from worst setup; ASCON slave-to-core became critical. |
| `phase3e_20261025_perf_125_ctxsnap` | Rejected | Core-configuration transaction snapshot: WNS -0.577 ns, TNS -243.717 ns, WHS +0.028 ns, memory DRC = 0. Worst path moves to DMA length counter through auth-stage LUTRAM write-enable. |
| `phase3f_20261025_perf_125_dmaret` | Rejected | DMA length/AD geometry snapshot: WNS -0.785 ns, TNS -221.729 ns, WHS +0.016 ns, memory DRC = 0. It improves aggregate negative slack but not the single worst path. |
| `phase3g_20261025_perf_125_bramauth` | Running | Auth-stage SRAM is rewritten as two synchronous inferred FPGA RAM banks. Firmware preflight passed; routed timing and post-route DRC are pending. |
| FPGA 150 MHz release closure | Next | Sign off 125 MHz after Phase 3g, then use the 1-round/cycle architecture at 150 MHz. 166.667/200 MHz are optional research only. |
