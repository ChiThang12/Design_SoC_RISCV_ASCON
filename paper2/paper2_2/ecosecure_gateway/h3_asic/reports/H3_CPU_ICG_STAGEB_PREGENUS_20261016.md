# H3 CPU-only ICG Stage-B pre-Genus candidate

Date: 2026-10-16 (ICT)  
Status: **superseded by the completed Genus result; CDC review remains**

## Scope

Only CPU0's pipeline clock can stop. The cache/memory interface, fabric,
CLINT, UART, ASCON and DMA remain on the root clock, so secure DMA throughput
and peripheral progress are not blocked by CPU WFI.

`h3_soc_top.ENABLE_CPU_WFI_ICG` remains default `0`. The low-power candidate
must explicitly set it to `1`; this preserves the accepted v7 timing/PD
configuration until Stage B is fully verified.

## Gate and wake contract

The CPU ICG closes only when all are true:

1. CPU has architecturally entered WFI.
2. CPU D-cache request is inactive. IFU/IMEM bridge requests may be held over
   WFI and retire on the root-clock fabric, so they do not block CPU gating.

The gate reopens for UART RX pending/start-bit AON wake, UART/ASCON external
IRQ, timer IRQ or software IRQ. The AON controller retains its wake-pending
state until CPU leaves WFI and then for three root-clock cycles. That hold
window was necessary: the first implementation cleared wake immediately after
CPU left WFI, allowing a resumed pipeline to re-enter WFI before the first
post-WFI instruction retired. The directed trace caught this and the corrected
protocol passes.

## Implementation and trace

- `h3_aon_clock_reset_ctrl` now owns `h3_cpu_clock_icg`.
- ASIC elaboration instantiates GPDK45 `TLATNTSCAX2` with explicit `SE` scan
  enable. RTL simulation uses a latch-based behavioral ICG, not a raw AND.
- New top-level optional trace outputs: `cpu_gate_request_o` and
  `cpu_clock_enabled_o`, alongside the Stage-A AON traces.
- The D-cache request is the canonical blocking quiescence condition. IFU and
  its direct-IMEM bridge remain in the root-clock fabric and may safely retire
  a held fetch while CPU WFI is clock-gated.

## Local evidence

`tb_h3_cpu_wfi_icg_stageb` passes and proves:

- CPU clock has zero rising edges while WFI/quiescent gate is closed;
- no instruction after WFI executes before wake;
- UART-style AON wake opens the ICG and retires a post-WFI store correctly;
- CPU returns safely to its next WFI.

Existing Stage-A wake and firmware KAT simulations also pass after the
controller change.

The prior server Xcelium 23.09-s001 consolidated run
`xrun_pre_cdc_20261016_222537` passes **18/18** groups: all earlier firmware,
ASCON, DMA, CPU, macro and SRAM-FIFO evidence remains green; it additionally
passes `cpu_wfi_icg_stageb`, Stage-A top wake, and the standalone 68/68
controller suite. During this run, the UART ECO workload exposed a
compatibility issue in an earlier draft: raw AON start-bit wake changed legacy
WFI behavior even while ICG was disabled. The released RTL now selects raw AON
wake only when `ENABLE_CPU_WFI_ICG=1`; default-off mode retains the proven
`uart_rx_pending` WFI behavior.

The updated server regression `xrun_pre_cdc_20261016_223158` passes **19/19**
groups, including the complete UART/context/ECO firmware workload with
`ENABLE_CPU_WFI_ICG=1`. It proves packet contexts, encrypt/decrypt, tamper,
power-mode transitions, WFI idle and subsequent UART wake while the CPU ICG is
active. Stage B is accepted for RTL functionality; it is not yet accepted for
timing, CDC, DFT or power claims.

After correcting the WFI quiescence condition, the refreshed server regression
`xrun_pre_cdc_20261017_075812` again passes **19/19**. IFU's direct-IMEM
request is level-held during WFI and is retired by the root-clock bridge; it
must not block CPU gating. CPU D-cache request remains the gate blocker.

## Idle activity evidence

`csh h3_asic/scripts/run_xcelium_cpu_icg_idle.csh` passes on the server and
produces the full-SoC gate/wake VCD:

```text
VCD: h3_asic/work/xrun_activity/h3_cpu_icg_idle.vcd
window: #148385000 to #648375000
duration: 50,000 root-clock cycles / 500 us at the 100-MHz simulation clock
```

The workload reaches production firmware ECO/WFI, verifies CPU clock gated,
and stops before the next packet. It is intended for idle dynamic-energy and
wake-latency analysis; it must not be compared to the active-DMA energy window.

## Completed Genus candidate

The candidate enables CPU ICG RTL by define, retains macro SRAM mapping and
keeps global inferred clock-gating disabled. It adds explicit `clk_cpu`
generated-clock and clock-gating checks in
`constraints/h3_soc_top_250mhz_cpu_icg.sdc`.

The user-run candidate completed normally as
`h3_250mhz_cpu_icg_stageb_20261017_081231`. Its complete structural/timing
assessment and the next Joules command are recorded in
[`H3_CPU_ICG_STAGEB_RESULT_20261017.md`](H3_CPU_ICG_STAGEB_RESULT_20261017.md).

Read after completion: `reports/timing.rpt`, `reports/qor.rpt`,
`reports/final_constraints.rpt`, `reports/gates.rpt`, and `RUN_PROVENANCE.txt`
under the printed `H3_SYNTHESIS_FINISHED RUN_DIR`.

## Required after Genus

1. Run Joules on the idle VCD using the completed Genus DB and report idle
   dynamic energy, wake latency and active-window non-regression separately.
2. Perform CDC/RDC review before giving `clk_aon` an independent oscillator.

This candidate cannot improve the active 1-KiB DMA Joules window if firmware
does not execute WFI. Its proper metric is matched idle-gap energy and wake
latency, separately from active throughput.
