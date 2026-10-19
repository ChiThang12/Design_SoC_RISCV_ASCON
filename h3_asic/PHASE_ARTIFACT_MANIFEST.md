# H3 ASIC Seven-Phase Roadmap: Stable Throughput + Low Power

Last updated: 2026-10-16 21:58 ICT

This is the ASIC evidence track for canonical `h3_soc_top`. It is separate
from FPGA board phases and their power claims. The two equal objectives are:

1. **Stable high throughput:** sustained ASCON/DMA operation at the declared
   clock, with repeatable cycle windows, correct data, and timing closure.
2. **Low power:** lower energy for the *same* secure workload, demonstrated
   with matched activity and ultimately post-route parasitics.

No result may claim ASIC power, energy, or final throughput from pre-layout
Genus vectorless estimates alone.

## Current position

The accepted pre-layout target remains **200 MHz**, and
`h3_200mhz_iter4_20261015_075246` remains the PD fallback. Genus closes 5-ns setup with WNS
`+208.6 ps`, TNS `0`; the critical path has moved from ASCON to CPU0
forwarding/branch/hazard logic. NIST KAT, the 74-case boundary regression and
1-KiB DMA pass with the same 1,158 active cycles. Matching Joules analysis
shows dynamic energy per transaction falls 27.96% while throughput doubles to
`1.41485 Gbit/s`. Phase 4 and the 200-MHz Phase-5A active-workload screen are
accepted; Phase 5B physical implementation is now the active gate.

The first 250-MHz `cpu_lowpower` run completed. It has WNS `+6.4 ps`, TNS
`0`, so it passes nominal setup but fails the required `+0.3 ns` pre-layout
margin. Matching Joules gives `86.98952 mW` dynamic and `0.403283 uJ` dynamic
energy per 1-KiB transaction: throughput improves 25%, but energy improves
only 0.132%. It is characterized, not accepted for PD.

Payload v2 also completed and is rejected: WNS falls to `+0.6 ps`, while
dynamic energy rises 0.024% versus v1. It removes the former ID/EX flush
endpoint, but the worst path moves to EX/MEM forwarding through the JALR
target adder into the IFU PC.

JALR fast-path v3 completes with WNS `+13.7 ps`: CPU/JALR is no longer
critical, but the bottleneck moves to context-selected `ad_len` through DMA
beat arithmetic and counter feedback. V3 still fails the `+0.3 ns` margin gate.

DMA configuration-snapshot v4 completed but is rejected for 250-MHz PD. It
moves the worst path out of DMA, but WNS is only `+3.2 ps`, max-transition
violations rise to 364, and matched Joules dynamic energy is `0.403933 uJ`,
about 0.161% above v1.

Multiplier-enable v5 completes with WNS `+25.3 ps`, improving v4 by `22.1 ps`
and moving the critical path out of CPU/multiplier into DMA ATU-to-AXI read
address generation. It still fails the required `+0.3 ns` margin and is not a
PD master. Its RTL is retained. The next isolated candidate is ATU source
snapshot v6, which captures the translated payload source on `dma_start` and
cuts the new path without adding a cycle. Verilator, 250-MHz DMA and the full
14-group Xcelium regression pass; DMA remains 1,158 cycles. V6 Genus completes
with WNS `+37.3 ps`, improves transition violations from 369 to 257 and removes
the ATU path, but still fails the `+0.3 ns` margin. The new worst path is CPU
WB forwarding through unsigned branch comparison to the IFU PC. See
[`reports/H3_250MHZ_MUL_ENABLE_V5_RESULT_20261016.md`](reports/H3_250MHZ_MUL_ENABLE_V5_RESULT_20261016.md)
and
[`reports/H3_250MHZ_ATU_SNAPSHOT_V6_RESULT_20261016.md`](reports/H3_250MHZ_ATU_SNAPSHOT_V6_RESULT_20261016.md).
Branch-compare v7 is now implemented, has passed all pre-Genus gates, and its
Genus/Joules result is complete. It
compares forwarded `rs1`/`rs2` directly for BEQ/BNE/BLT/BGE/BLTU/BGEU and
bypasses unrelated ALU operand selectors without changing pipeline stages,
redirect or flush. Directed Xcelium passes 13/13 cases with MEM/WB forwarding
plus a load-use branch; the consolidated server regression passes 15/15
groups; the 250-MHz 1-KiB DMA window remains 1,158 cycles; and a matching
power VCD is preserved. V7 Genus returns WNS `+44.4 ps`, TNS `0`, and moves
the critical path from branch redirect to ALU SUB → EX/MEM. Per PD direction,
this is sufficient to stop timing-only RTL work and begin power/dataflow work.
Matched Joules gives `0.404140 uJ` dynamic energy per 1-KiB transaction;
the main active-DMA RTL hotspot is now the 64/128-entry DMA FIFOs, not CPU
branch logic. See
[`reports/H3_250MHZ_BRANCH_COMPARE_V7_RESULT_20261016.md`](reports/H3_250MHZ_BRANCH_COMPARE_V7_RESULT_20261016.md).
The current H3 remains single-clock, so v5--v7 do not claim CDC closure.

DMA SRAM-FIFO v8 has completed as a measured Phase-4 low-power candidate. It replaces
the 64/128-entry DMA FIFO register arrays with four explicit
`MEM2_512X32` macros while preserving FWFT and simultaneous push/pop. Whole-SoC
lint, directed behavioral/macro tests, 250-MHz firmware DMA and the expanded
server regression pass; the active window remains exactly 1,158 cycles and
DMA stress remains 7/7 through 8 KiB. The consolidated regression is now
16/16 groups. It maps 76 SRAM macros and 40 ICGs, preserves WNS `+44.4 ps`
and lowers matched SoC dynamic energy 1.292%, but increases local FIFO dynamic
19.44% and area 1.3515% because 512-word macros are oversized. V8 is retained
as evidence, not promoted as the main low-power architecture. See
[`reports/H3_DMA_SRAM_FIFO_V8_RESULT_20261016.md`](reports/H3_DMA_SRAM_FIFO_V8_RESULT_20261016.md).

Stage-A AON/reset/wake is now integrated in canonical `h3_soc_top`: the UART
start-bit detector drives a retained wake request, the H3-local controller
returns one acknowledgement pulse, AON reset is independent of software reset,
and request/ack/pending/reset trace ports are available. Both clocks remain
intentionally bypassed (`clk_aon == clk_cpu == clk`), so no power claim or CDC
claim is made. Local directed controller, real top-level UART-edge wake, and
full-SoC KAT tests pass; server Xcelium
`xrun_pre_cdc_20261016_221104` passes 17/17 groups with the Stage-A integration
included. See [`reports/H3_AON_STAGEA_INTEGRATION_20261016.md`](reports/H3_AON_STAGEA_INTEGRATION_20261016.md).

The consolidated server Xcelium pre-CDC gate previously passed all 16 test groups:
14 canonical-H3 groups plus the standalone `clk_reset_ctrl` group. The H3
coverage includes firmware KAT/DMA/UART, 74 NIST boundary cases, DMA stress,
CPU control-flow/WFI, directed v7 conditional branches, power control, SRAM
macro behavior and multiplier-enable v5. The standalone AON/ICG/reset block
passes 68/68 checks. This closes the
pre-CDC simulation gate only; it does not close CDC because the block is not
yet instantiated in `h3_soc_top`, whose UART AON pins and functional blocks
still use the same top-level `clk`. See
[`reports/H3_XCELIUM_PRE_CDC_REGRESSION_20261016.md`](reports/H3_XCELIUM_PRE_CDC_REGRESSION_20261016.md).

The complete pre-Genus audit is recorded in
[`reports/H3_200MHZ_SOC_PREGENUS_AUDIT_20261015.md`](reports/H3_200MHZ_SOC_PREGENUS_AUDIT_20261015.md).
It also records two derived-reset warnings that are intentionally deferred to
a separate reset/physical-design candidate rather than mixed into the current
ASCON timing experiment.

Two pre-layout Genus runs are now preserved:

```text
baseline  h3_syn_20261013_202839
          WNS +0.5114 ns, TNS 0
          5,575 max-transition violations

optmed    h3_macro_optmed_20261014_071447
          reported slack +4.8 ps, TNS 0
          max-transition/max-capacitance/max-fanout: no violations
          not accepted as robust throughput reference because timing margin is too small
```

The completed Phase-3 macro baseline remains the reference because it has
usable setup margin. The `optmed` run is retained as a DRC-clean comparison,
not as the throughput reference.

The Joules 23.10 flow has run successfully from the baseline Genus database
with a passing Xcelium KAT VCD. The corrected KAT completed at `1.552125 ms`;
Joules average screening reported `10.9613 W` total with memory at `99.74%`.
This is a functional baseline, not a low-power claim. The first ECO/PERF
packet screen now exists and both profiles pass, but average total power rounds
to `10.9619 W` for both; ECO is lower by only `12.5 uW` (`0.000114%`). SRAM
leakage is about `10 W`, or `99.74%` of total, and trace finish times differ by
`320 ns`. The comparison is therefore recorded but not accepted. Innovus/Voltus
post-route evidence does not yet exist. See
[`reports/H3_JOULES_ECO_PERF_20261014.md`](reports/H3_JOULES_ECO_PERF_20261014.md).

| Phase | Objective and acceptance gate | Current status |
| --- | --- | --- |
| 0 | **Functional foundation.** Canonical RTL regression passes ASCON KAT/boundaries, DMA 1--8 KiB, context isolation, fail-closed decrypt, UART/boot, and macro-wrapper behavior. | **CLOSED for single-clock evidence.** Server Xcelium `xrun_pre_cdc_20261016_221104`: 17/17 groups PASS, including real-top Stage-A AON UART wake and standalone AON/ICG/reset checks. Integrated multi-clock CDC remains open. |
| 1 | **Technology and memory readiness.** Select max/min Liberty, LEF, QRC, voltage/corners, and verified SRAM wrapper mapping. Macro logical mapping, Liberty timing/power view, and LEF physical geometry/pins must agree before PnR. | **PARTIAL; SIGNAL PIN/GEOMETRY PASS, POWER VIEWS FAIL SIGNOFF QUALITY.** Liberty bus widths/directions agree with LEF signal pins and geometry. Vendor metadata incorrectly declares `memory().address_width=10` for the 9-bit `MEM2_512X32` and 12-bit `MEM2_4096X32`; imported binding must be checked. All SRAM max/min files are byte-identical at `1.08 V / 125 C`, lack sleep/retention pins, and assign exactly `100 mW` leakage per macro. Characterized power views and post-route QRC extraction remain open. |
| 2 | **Constraint and measurement contract.** Define clock, IO/reset assumptions, cycle-counter windows, throughput formula, ECO/PERF workload schedule, SAIF/VCD scope, and power observation window. Timing lint must have no unexplained endpoint/exception issue. | **PARTIAL, 200-MHz PRE-LAYOUT CONTRACT DEFINED.** Candidate SDC is 5.000 ns with 0.100-ns uncertainty and matched baseline IO assumptions. Active-DMA contract is 1,158 cycles; throughput is `1.41485 Gbit/s`. A matching 5-ns Xcelium VCD exists with a `5.795 us` trimmed interval. Post-route clock/IO assumptions and power normalization remain open. |
| 3 | **Macro synthesis baseline.** Produce reproducible Genus netlist, reports, macro counts, area, setup/hold/DRC review, and baseline vectorless estimate. It is a screening artifact, not a final power result. | **CLOSED as a baseline.** Run `h3_syn_20261013_202839`: 100 MHz setup WNS +0.5114 ns, TNS 0, explicit SRAM macros, reports/netlist/Innovus DB exported. |
| 4 | **RTL + power-first optimization for stable throughput.** Use Joules hierarchy/activity to locate waste, make one RTL low-power change at a time, preserve the existing baseline interface and retain throughput-cycle evidence. | **V7 TIMING REFERENCE; V8 EVALUATED.** V8 preserves 1,158 cycles and WNS `+44.4 ps`, eliminates 22k FIFO-register leaf cells and reduces SoC dynamic 1.292%, but oversized macros raise FIFO dynamic 19.44% and reported area 1.3515%. Retain evidence; do not make it the low-power master. |
| 5 | **Post-route high-throughput and low-power evidence.** Complete route, post-route STA and SPEF. Run identical ECO/PERF secure packet workloads with matched SAIF/VCD. Report dynamic, leakage, total power, energy/packet, throughput and timing separately. | **5A V7/V8 ACTIVE-DMA COMPARISON COMPLETE.** V8 dynamic energy is `0.398919 uJ` per 1-KiB transaction versus v7 `0.404140 uJ`, but the reported +0.4 W macro leakage is placeholder collateral. Next active-power work must seek a capacity-matched macro or reduce DMA data movement; idle AON remains separate. |
| 6 | **Final claim package.** Reproducible archive for baseline and accepted optimization: RTL revision, scripts, PDK/PVT provenance, activity, reports, waveforms, timing/area/power tables, throughput formula, and limitations. | **PARTIAL.** Provenance/report structure and first baseline summary exist; final post-route and matched-workload evidence is missing. |

### Item 11 — AON/clock-domain integration: STAGE A RTL COMPLETE

The standalone concepts are now integrated into `h3_soc_top` as a same-clock
Stage-A controller and accepted by server Xcelium (17/17 groups). Do not claim CDC closure: a later candidate
must define CPU/performance, peripheral and AON domains; use
synchronizers/handshakes/asynchronous FIFOs as appropriate; synchronize reset
release per domain; and pass asynchronous-clock Xcelium plus structural CDC/RDC
review. Only after those gates should a multi-clock Genus SDC/database be
requested.

## Phase execution detail

### Phase 0 — Functional foundation: CLOSED

Required evidence:

- NIST ASCON KAT and boundary lengths.
- Two-context isolation and context-latch behavior.
- DMA payloads from 1 KiB through 8 KiB.
- Valid decrypt, tampered tag, zero plaintext on authentication failure.
- UART packet protocol, boot path and power-manager behavior.
- ASIC SRAM wrapper tests and top elaboration with `ASIC_SRAM_MACRO`.

This phase protects both later objectives: throughput measurements are useless
if the payload result is wrong, and power comparisons are invalid if ECO/PERF
do not produce identical secure results.

### Phase 1 — Technology and memory readiness: PARTIAL

Confirm before physical design:

1. Max/min Liberty labels match the declared PVT and voltage.
2. Every instantiated SRAM has matching Liberty and LEF dimensions, pins,
   ports and timing direction.
3. The final netlist contains the expected macro cells.
4. Macro read latency, write behavior and byte-strobe assumptions match the
   RTL wrapper contract.

The Genus baseline proves logical macro mapping. The pin/geometry audit proves
that Liberty buses/directions match the LEF signal pins and that every pin has
physical geometry. It also finds incorrect vendor `memory().address_width`
metadata for `MEM2_512X32` and `MEM2_4096X32`; do not edit vendor collateral,
but verify imported binding in Genus/Innovus. The deep power audit proves the
current SRAM power views are not capacity-sensitive: every macro is charged
100 mW leakage and max/min files are identical. Do not use absolute SRAM power
for a silicon claim. Characterized-corner and post-route QRC consistency remain
open before physical/signoff claims.

### Phase 2 — Constraint and measurement contract: PARTIAL

The preserved reference SDC is 100 MHz; the active candidate SDC is 200 MHz
(`5.000 ns`). Before signoff, record:

- clock period, uncertainty, transition and PVT;
- input/output delay and drive/load assumptions;
- reset recovery/removal treatment;
- setup, hold, max-transition, max-capacitance and fanout criteria;
- DMA measurement start/end events;
- UART transfer time excluded from accelerator throughput;
- ECO/PERF packet schedule, nonce/context sequence and idle gaps;
- SAIF/VCD scope, observation window and activity source.

The current baseline has zero multiple-driver findings, but one timing
exception has no effect and IO/reset assumptions remain provisional.

### Phase 3 — Macro synthesis baseline: CLOSED as reference

Reference run: `h3_syn_20261013_202839`.

Accepted baseline evidence:

- setup WNS `+0.5114 ns`, TNS `0` at 100 MHz;
- 137,804 leaf instances;
- total estimated area `40,677,173.112`;
- 48 `MEM1_256X32`, 4 `MEM2_1024X32`, 48 `MEM2_4096X32`;
- netlist, SDC, reports and Innovus database exported.

The vectorless `10.9894 W` result is retained only as a screening reference.
It is not the low-power result because memory leakage contributes approximately
99.54% and no post-route parasitics or matched activity are present.

### Phase 4 — RTL + pre-layout synthesis closure: ACCEPTED AT 200 MHz

> **User-controlled Genus policy (2026-10-14):** Power analysis and RTL
> optimization continue autonomously with the existing baseline database.
> When a new RTL revision needs Genus, provide the script and stop; the user
> launches Genus and reports completion before the flow continues. Do not run
> Genus or `iverilog` autonomously.

#### Immediate work queue (do in this order)

0. **Close the isolated v8 SRAM-FIFO experiment.** It maps 76 macros/40 ICGs,
   has WNS `+44.4 ps`, no unresolved modules and matched dynamic energy
   `0.398919 uJ`; retain its evidence but keep v7 as the PD/timing reference.
   The next active-power candidate needs a capacity-matched macro or less DMA
   data movement, not another FIFO-depth change.

1. **Preserve the accepted ICG reference.** Keep
   `h3_sram_port_icg_20261014_190326`, its 72-macro/32-ICG netlist, reports,
   active-DMA VCD and fixed50k ECO/PERF reports.
2. **Preserve the accepted 200-MHz candidate.** NIST KAT, 74-case boundary
   regression, DMA Xcelium, 5-ns Genus timing and matched Joules active power
   all pass. Archive `h3_200mhz_iter4_20261015_075246`; do not rerun the
   superseded mode0-only script.
3. **Carry Phase-1 warnings into tool import.** SRAM signal pin/direction and
   geometry checks pass. Confirm that Genus/Innovus bind the actual 9-/12-bit
   address buses despite the two incorrect vendor `memory().address_width`
   metadata fields; do not edit the PDK files.
4. **Start Innovus import/floorplan/place/CTS.** Use only the accepted 200-MHz
   DB. Replace the generated slow/slow setup-and-hold view with slow/late for
   setup and fast/early for hold. Review the 32 gated macro
   clock branches, clock-gating setup/hold checks, skew and generated clock
   propagation; do not enable global inferred gating in this run.
5. **Route and extract SPEF.** Close setup/hold, transition, capacitance,
   fanout and physical DRC with actual parasitics.
6. **Repeat matched power measurements.** Use the same active-DMA and
   fixed50k VCD contracts on the routed revision; report clock, logic and SRAM
   separately and do not treat placeholder SRAM leakage as silicon power.

The first Joules screening artifact is archived in
`reports/H3_JOULES_FIRST_SCREEN_20261014.md` and is not an optimization
result.

The accepted SRAM-port ICG gate is:

```text
setup WNS +511.4 ps, TNS 0
macro count exactly 72; TLATNCAX2 count exactly 32
area +0.000475%; active cycles unchanged at 1,158
active dynamic -94.9455%; fixed50k dynamic about -94.54%
Xcelium full-SoC and macro-mode regressions pass
```

The old `syn_opt=medium` run remains only a synthesis-effort comparison. The
accepted low-power result comes from the explicit SRAM-port ICG RTL/library
mechanism and matched activity, not from synthesis effort alone.

#### RTL optimization loop

For every RTL candidate, change one mechanism at a time and create a new run
ID. Recommended order for H3:

1. **Configuration-aware hardware pruning:** do not instantiate CPU/cache
   hardware disabled by immutable ASIC build parameters. This is the active
   `cache_prune` candidate.
2. **ASCON operand isolation:** hold S-box/permutation inputs when ASCON is
   inactive; do not alter active-cycle state transitions.
3. **DMA/FIFO enables:** stop counters, pointers and datapath registers when
   the engine is idle or back-pressured; do not reduce FIFO depth again.
4. **Safe memory CE gating:** only where the SRAM protocol exposes a valid
   access condition and synchronous read latency is preserved.
5. **CPU/WFI register enables:** reduce CPU switching during empty-RX idle
   periods while preserving FIFO-level wake-up.
6. **Context/data reuse:** avoid repeated key/nonce/context reloads and AXI
   transfers; preserve context-latch isolation.
7. **AON-aware clock-enable restructuring:** only after defining always-on
   wake/reset ownership; then let Genus infer library ICG. Never write
   `clk & enable` manually.

Each candidate must pass this short loop before Joules or PD:

```text
one RTL change
  -> RTL regression and macro-wrapper tests
  -> functional/reference comparison
  -> Genus macro synthesis
  -> timing/area/transition/fanout review
  -> Joules ECO/PERF screening if the candidate is structurally sound
```

RTL candidate acceptance requires identical ciphertext/tag, tamper
fail-closed behavior, no DMA cycle regression beyond the declared tolerance,
no macro-count change unless intentional, acceptable WNS/TNS, and a measured
activity or power improvement. A lower vectorless power number alone is not
enough.

The accepted run contains the required Phase-4 synthesis artifacts:

- `qor.rpt`, `timing.rpt`, `area.rpt`, `gates.rpt` and `power.rpt`;
- `final_constraints.rpt` using the supported Genus report command;
- `timing_lint.rpt` and `check_design_unresolved.rpt`;
- final netlist and SDC;
- macro instance counts and max-transition/max-capacitance/fanout counts;
- comparison against `h3_syn_20261013_202839`.

Joules has now passed this gate. Innovus must use the preserved candidate DB,
netlist and constraints; a better vectorless power number cannot compensate
for a timing or design-rule failure.

Configuration-aware cache pruning is the structural baseline, SRAM-port ICG
is the accepted low-power layer, and the hardware-mode fix inside
`h3_200mhz_iter4` removes a simulation-only structure before PD. ASCON operand
isolation is the next RTL research
candidate only after this corrected ICG design has a separate PD result.
CPU/WFI and AON/domain gating remain separate experiments.

After it finishes, make the decision:

| Result | Next action |
| --- | --- |
| Transition improves and timing/area remain acceptable | Start Innovus import/floorplan/CTS trial. |
| Transition remains high but timing is good | Investigate buffering, fanout, clock strategy and macro loads before RTL changes. |
| Timing or area regresses badly | Keep the low-effort baseline and profile critical paths before another experiment. |
| Macro count or functionality changes unexpectedly | Stop and debug elaboration/macro wrapper mapping. |

Throughput must be measured using a deterministic cycle window:

```text
DMA throughput = payload_bytes * 8 * clock_hz / DMA_active_cycles
```

Report payload size, context, mode, clock, start/end event and at least five
runs with median and spread. Do not divide UART elapsed time by payload size.

### Phase 5 — Joules screening complete; post-route evidence open

Phase 5 has two sub-gates.

#### Phase 5A — Joules pre-layout screening

Use the same RTL/netlist revision and matched workloads:

```text
PERF = polling while waiting for RX data
ECO  = WFI while RX FIFO is empty, FIFO-level wake on input
```

The stimulus must contain active packets and idle gaps. Archive waveform type,
scope, frame count, packet count, payload/context/nonce schedule and whether
the tool used time-based or average analysis. A one-frame idle waveform is not
valid evidence.

Phase 5A passes only when ECO and PERF produce identical ciphertext/tag
outputs, ECO reduces switching for the matched idle workload, active DMA
cycles do not regress, and the power breakdown is archived by hierarchy.
Joules selects candidates; it does not replace post-route power.

The SRAM-port ICG candidate passes Phase 5A: active-DMA dynamic energy falls
from `11.0900 uJ` to `0.560545 uJ`, and fixed50k ECO/PERF dynamic energy falls
to `20.3667/20.4058 uJ`. Flop annotation is 99.60%, but SRAM output annotation
is only 3.22%, so this is strong relative screening—not signoff.

#### Phase 5B — Innovus/Voltus post-route confirmation

This phase combines the two project goals under one controlled experiment.

For stable high throughput, close:

- post-route setup/hold and design rules;
- clock frequency and voltage;
- DMA active-cycle count and throughput;
- output/reference verification for every payload;
- sustained repeated packets, not only one transaction.

For low power, use the same routed netlist and compare:

```text
PERF = CPU polls UART while waiting
ECO  = CPU executes WFI while RX FIFO is empty
```

Keep identical clock, voltage, PVT, payloads, nonce/context sequence, packet
count, idle gaps, reset sequence and observation window. Report:

- dynamic power;
- leakage power;
- total power;
- energy per packet;
- throughput and energy efficiency (`Gbps/W` or `nJ/packet`);
- memory and clock power if the tool provides the breakdown.

Only this matched post-route comparison can support a strong ASIC low-power
claim. If Joules is unavailable on the server, record it as an environment
blocker and do not silently substitute Genus vectorless power.

### Phase 6 — Final claim package: OPEN

The final package is complete only when it contains both a throughput table and
a power table tied to the same design revision:

- RTL revision/hash and exact scripts;
- PDK, Liberty/LEF/QRC, PVT, voltage and clock;
- Genus, Innovus and Voltus/Joules versions;
- synthesis and post-route netlists;
- SDC, SPEF, timing/area/design-rule reports;
- ECO/PERF SAIF/VCD and workload description;
- throughput formula and cycle-window evidence;
- dynamic/leakage/total power and energy/packet;
- secure output verification and tamper fail-closed evidence;
- explicit limitations separating FPGA, pre-layout ASIC and post-route ASIC.

## Optimization funnel

Use Genus as the screening loop and full physical design as the confirmation
loop:

```text
one RTL/SDC/synthesis change
  -> RTL regression
  -> Genus timing + area + transition + screening power
  -> select candidate
  -> Innovus + SPEF + matched ECO/PERF Voltus/Joules
  -> accept only if throughput and energy objectives both improve
```

Run full physical design immediately for changes to SRAM architecture/count,
clock-gating architecture, pipeline depth, target voltage/frequency/PVT,
floorplan, macro placement or power grid. Small synthesis-effort and local RTL
changes can stay in the Genus screening loop first.

## Current baseline facts

The completed macro baseline is documented in
[`reports/H3_GENUS_BASELINE_20261013.md`](reports/H3_GENUS_BASELINE_20261013.md).

The AON/clock-gating architecture review is documented in
[`reports/H3_AON_CLOCK_GATING_ARCH_REVIEW_20261014.md`](reports/H3_AON_CLOCK_GATING_ARCH_REVIEW_20261014.md).
The active H3 top has Stage-A AON reset/wake plumbing but is still single-clock;
the draft inferred-ICG run remains on hold until CPU quiescence, CPU wake and
the CPU/crypto/peripheral/AON partition are verified.
This does not block the current SRAM-port ICG candidate: it gates only a macro
port when that same port CE is inactive and creates no architectural clock
domain or wake protocol.

CPU-only ICG Stage B is now implemented as an explicit, default-off candidate.
It gates only CPU0 after WFI plus verified canonical bus quiescence; it does
not gate ASCON/DMA/UART/fabric. A directed test found and corrected an early
wake-release bug using gate/wake trace signals. Server Xcelium
`xrun_pre_cdc_20261016_223158` passes 19/19, including the full UART/context/
ECO firmware workload with ICG enabled; it also caught and corrected a
default-off UART ECO compatibility issue. Matched idle VCD/wake-latency,
generated-clock SDC and CDC/RDC review remain required before any user-run
Genus candidate. See
[`reports/H3_CPU_ICG_STAGEB_PREGENUS_20261016.md`](reports/H3_CPU_ICG_STAGEB_PREGENUS_20261016.md).

The idle measurement and synthesis collateral are now ready: server Xcelium
`xrun_pre_cdc_20261017_075812` passes 19/19, and the 50,000-cycle full-SoC
ECO/WFI gate/wake VCD is at `h3_asic/work/xrun_activity/h3_cpu_icg_idle.vcd`.
The user-run CPU-ICG Genus result `h3_250mhz_cpu_icg_stageb_20261017_081231`
is structurally valid: one `TLATNTSCAX2` is mapped, CPU0 uses `clk_cpu`, WNS
is `+18.9 ps`, TNS is zero and no setup path violates at 250 MHz. It consumes
only `+161.246 um2` total area versus v8, but loses 25.5 ps timing margin, so
The latest CPU-ICG Stage-B run is the canonical PD handoff under the project
rule that positive WNS is sufficient for PD ownership. Joules idle screening
also completes:
CPU0 dynamic is `26.275 uW`, CPU ICG dynamic is `0.401 uW`, and whole-design
dynamic is `28.099 mW`. The reported `7.62813 W` total is 99.63% placeholder
SRAM leakage, not an ASIC power claim. The identical ungated 500-us idle VCD
passes Xcelium and its matching Genus/Joules flow is complete. The gated CPU
lowers CPU0 dynamic `1.468107 -> 0.026274 mW` (`-98.2103%`) and SoC dynamic
`29.540688 -> 28.098659 mW` (`-4.8815%`), saving `0.721015 uJ` in the matched
500-us idle window. Keep the CPU ICG as the accepted idle-energy feature; do
not conflate either idle result with active-DMA power. A fresh Stage-B active
DMA Xcelium/Joules run preserves 1,158 cycles / `1.768566 Gbit/s` and reports
`89.660390 mW` dynamic, `0.415666 uJ` per 1-KiB packet. Freeze RTL and Genus
optimization; proceed to PD CTS/route/SPEF and characterized SRAM power. See
[`reports/H3_FINAL_ICG_POWER_PERF_FREEZE_20261017.md`](reports/H3_FINAL_ICG_POWER_PERF_FREEZE_20261017.md).

```text
top              h3_soc_top
clock            100 MHz / 10.000 ns
setup            WNS +0.5114 ns, TNS 0
SRAM instances   20 MEM1_256X32, 4 MEM2_512X32, 48 MEM2_4096X32
implementation   cache-prune baseline + accepted SRAM-port ICG candidate
ICG              32 TLATNCAX2; global inferred/domain gating disabled
candidate setup  WNS +0.5114 ns, TNS 0
open DRC         5,519 transition; 552 capacitance; 289 fanout violations
```

The `10.9894 W` Genus vectorless number is not accepted ASIC power evidence:
the selected memory models contribute approximately 99.54% of that estimate.

## Optimization policy

Use a funnel, not full physical design for every edit:

```text
one RTL / SDC / synthesis change
  -> RTL regression
  -> Genus timing + area + DRC + screening power
  -> accept/reject candidate
  -> Innovus + SPEF + matched ECO/PERF power only for accepted candidates
```

Run full PD immediately when an experiment changes SRAM architecture/count,
clock-gating architecture, pipeline depth, target frequency/voltage/corner, or
floorplan/power grid. For small synthesis/RTL candidates, use Genus first.

## Required metrics

Every accepted optimization records both objectives; neither substitutes for
the other.

| Stable-throughput metrics | Low-power metrics |
| --- | --- |
| Clock/PVT/voltage; WNS/TNS; transition/cap/fanout | Dynamic, leakage and total power |
| DMA start-to-final-write cycles; payload bytes; context; 5-run median | Energy per packet and activity observation window |
| Payload/cycles × clock; separately from UART transport time | ECO/PERF same packet, nonce/context sequence and idle gaps |
| Output/reference verification and tamper fail-closed check | SAIF/VCD scope, SPEF status and netlist revision |
