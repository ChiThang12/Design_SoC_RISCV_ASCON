# H3 active-DMA power profile and SRAM-port ICG candidate

Date: 2026-10-14 ICT  
Baseline DB: `h3_cache_prune_20261014_154336`  
Candidate DB: `h3_sram_port_icg_20261014_190326`  
Candidate state: **accepted for physical-design confirmation**

## Measured active workload

The full-SoC Xcelium test performs a 1-KiB DMA encrypt followed by valid and
tampered decrypt checks. Waveform dumping starts at the first assertion of
`dma_busy` and stops after the first encryption completes. The trailing
testbench-finish timestamp is removed from the power VCD.

- functional result: encrypt/decrypt/tamper PASS;
- DMA event window: cycle `458182--459340`, or `1,158` cycles;
- VCD interval: `4.581855--4.593445 ms`, or `11.590 us`;
- 100-MHz event-window throughput: `707.43 Mbit/s` (`0.88428 byte/cycle`);
- UART transport is excluded from this throughput calculation.

## Baseline Joules active-window result

| Metric | Value |
| --- | ---: |
| Leakage | 7.200067 W |
| Internal | 0.954419 W |
| Switching | 2.44406 mW |
| Total | 8.15693 W |
| Dynamic power | 0.956863 W |
| Dynamic energy / 11.590-us VCD | 11.0900 uJ |

The hierarchy identifies the dominant internal-power contributors:

| Block | Internal power |
| --- | ---: |
| IMEM SRAM hierarchy | 573.120 mW |
| DMEM SRAM hierarchy | 271.864 mW |
| Auth-stage SRAM, four macros | 79.968 mW |
| DMA total excluding most SRAM contribution | about 6.39 mW |
| ASCON CPU core | 2.740 mW internal + 1.843 mW switching |

Memory internal power is about `924.861 mW`, or 96.7% of measured dynamic
power. Each auth-stage macro consumes about `19.9914 mW` internal even though
encryption does not use decrypt staging. This points to continuously toggling
macro CK pins while CE is inactive.

Qualification: flop annotation is 99.60%, but memory-output annotation is
only 3.22% because the supplied SRAM Liberty outputs lack Boolean functions.
Genus `p004` and Joules `p104` also differ, and Joules reports RTLStim2Gate
disabled. The numbers are therefore pre-layout relative screening, not
signoff or absolute silicon power.

## Candidate Genus gate: PASS

The user-run Genus synthesis completed normally. The candidate preserves the
72-macro cache-pruned topology and maps 32 architectural `TLATNCAX2` ICG
cells. Global inferred clock gating remains disabled.

| Metric | Cache-prune baseline | SRAM-port ICG | Delta |
| --- | ---: | ---: | ---: |
| Setup WNS | +511.4 ps | +511.4 ps | unchanged |
| TNS / violating paths | 0 / 0 | 0 / 0 | unchanged |
| Cell area | 38,793,973.196 um2 | 38,794,157.534 um2 | +184.338 um2 (+0.000475%) |
| Leaf instances | 136,214 | 136,250 | +36 |
| Sequential / combinational | 44,580 / 91,634 | 44,612 / 91,638 | +32 / +4 |
| Max-transition violations | 5,575 | 5,519 | -56 |
| Max-capacitance violations | 552 | 552 | 0 |
| Max-fanout violations | 287 | 289 | +2 |

There are no unresolved references or empty modules. Timing lint reports no
unconnected/logic clocks, sequential clock pins without waveforms, or
generated clocks without waveforms. The remaining transition/capacitance
violations are a physical-design closure item, not a synthesis failure.

The focused Xcelium macro-mode regression also passes with the actual
`ASIC_SRAM_MACRO` path, the `TLATNCAX2` simulation model and `MEM2_512X32`.
This directly checks gated-port read/write behavior in
`tb_h3_auth_stage_sram`.

## Candidate Joules result: PASS pre-layout screening

The exact same 11.590-us active-DMA VCD gives:

| Active 1-KiB DMA metric | Cache-prune baseline | SRAM-port ICG | Improvement |
| --- | ---: | ---: | ---: |
| Leakage | 7.200067 W | 7.200070 W | model-equivalent |
| Internal | 0.954419 W | 0.0456181 W | -0.908801 W |
| Switching | 2.44406 mW | 2.74642 mW | +0.30236 mW ICG overhead |
| Dynamic | 0.956863 W | 0.0483645 W | -94.9455% |
| Total | 8.15693 W | 7.24843 W | -11.1378% |
| Dynamic energy / window | 11.0900 uJ | 0.560545 uJ | -10.5295 uJ |

Memory internal power falls from `924.861 mW` to `16.0417 mW`
(`-98.2655%`). IMEM, DMEM and auth-stage SRAM internal power fall from
`573.120/271.864/79.968 mW` to `8.937/7.207/0.006 mW`. ASCON-core power is
unchanged, which is expected because this candidate does not gate or alter the
permutation datapath.

The matched fixed-window idle/background profiles also pass:

| 50,000-cycle profile | Baseline dynamic | Candidate dynamic | Reduction | Candidate dynamic energy |
| --- | ---: | ---: | ---: | ---: |
| ECO | 0.746019 W | 0.0407343 W | 94.5398% | 20.3667 uJ |
| PERF | 0.745917 W | 0.0408124 W | 94.5286% | 20.4058 uJ |

The VCD value-change intervals are `499.990 us`; nominally these represent
50,000 cycles at 100 MHz. ECO is `78.118 uW` lower than PERF in the candidate,
but that small CPU-mode difference is not promoted as a separate claim. The
accepted result is the much larger, repeatable SRAM-port clock reduction.

## Candidate mechanism

`h3_core/rtl/h3_sram_macros.v` now instantiates the GPDK45 Liberty/LEF ICG
`TLATNCAX2` on SRAM macro clock ports. One ICG is shared by byte lanes with the
same bank/port enable. Its enable is exactly the existing access-qualified CE
condition.

The candidate deliberately does not:

- write a raw `clk & enable` expression;
- gate the SoC, CPU, ASCON, UART or fabric clock domains;
- enable global Genus inferred clock gating;
- change SRAM count/capacity, ASCON datapath or DMA FIFO depth;
- change the active-DMA cycle count.

The GPDK45 library also contains `TLATNTSCAX2` with CK/E/SE/ECK for a future
scan-aware domain-gating architecture. The local SRAM-port candidate uses the
non-test ICG; memory test accesses remain possible through the normal CE path.

## Decision and next gate

The candidate passes the Phase-4 functional, structure, timing, area and
pre-layout power gates. It replaces `cache_prune` as the preferred candidate
for the next experiment, while `cache_prune` remains the comparison baseline.

Because this change creates 32 gated macro-clock branches, the next required
step is Innovus import, floorplan/place and CTS—not another RTL optimization
or Genus run. Physical-design acceptance requires successful clock-tree and
clock-gating checks, post-CTS/post-route setup and hold closure, routed DRC,
SPEF extraction, and activity-based power remeasurement. The final report
must keep SRAM leakage separate because the supplied SRAM Liberty views assign
the same non-credible 100-mW leakage to every macro. Coarse AON/domain gating
and global inferred ICG remain independent later candidates.
