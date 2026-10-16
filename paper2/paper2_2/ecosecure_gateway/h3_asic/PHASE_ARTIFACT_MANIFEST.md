# H3 ASIC Seven-Phase Roadmap: Stable Throughput + Low Power

Last updated: 2026-10-15 22:35 ICT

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

The active next timing candidate is `dma_cfg_snapshot_v4`. It captures AD
transaction geometry at `dma_start`, eliminating the context mux and length
rounding arithmetic from in-flight DMA counter feedback. Xcelium preserves
the 1,158-cycle DMA result at 250 MHz and matched ECO/PERF profiles pass. Its
Genus characterization is pending; see
`reports/H3_CPU_250MHZ_POWER_CDC_PLAN_20261015.md`. The current H3 remains a
single-clock design, so this candidate does not claim CDC closure.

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
| 0 | **Functional foundation.** Canonical RTL regression passes ASCON KAT/boundaries, DMA 1--8 KiB, context isolation, fail-closed decrypt, UART/boot, and macro-wrapper behavior. | **CLOSED** for RTL simulation evidence. |
| 1 | **Technology and memory readiness.** Select max/min Liberty, LEF, QRC, voltage/corners, and verified SRAM wrapper mapping. Macro logical mapping, Liberty timing/power view, and LEF physical geometry/pins must agree before PnR. | **PARTIAL; SIGNAL PIN/GEOMETRY PASS, POWER VIEWS FAIL SIGNOFF QUALITY.** Liberty bus widths/directions agree with LEF signal pins and geometry. Vendor metadata incorrectly declares `memory().address_width=10` for the 9-bit `MEM2_512X32` and 12-bit `MEM2_4096X32`; imported binding must be checked. All SRAM max/min files are byte-identical at `1.08 V / 125 C`, lack sleep/retention pins, and assign exactly `100 mW` leakage per macro. Characterized power views and post-route QRC extraction remain open. |
| 2 | **Constraint and measurement contract.** Define clock, IO/reset assumptions, cycle-counter windows, throughput formula, ECO/PERF workload schedule, SAIF/VCD scope, and power observation window. Timing lint must have no unexplained endpoint/exception issue. | **PARTIAL, 200-MHz PRE-LAYOUT CONTRACT DEFINED.** Candidate SDC is 5.000 ns with 0.100-ns uncertainty and matched baseline IO assumptions. Active-DMA contract is 1,158 cycles; throughput is `1.41485 Gbit/s`. A matching 5-ns Xcelium VCD exists with a `5.795 us` trimmed interval. Post-route clock/IO assumptions and power normalization remain open. |
| 3 | **Macro synthesis baseline.** Produce reproducible Genus netlist, reports, macro counts, area, setup/hold/DRC review, and baseline vectorless estimate. It is a screening artifact, not a final power result. | **CLOSED as a baseline.** Run `h3_syn_20261013_202839`: 100 MHz setup WNS +0.5114 ns, TNS 0, explicit SRAM macros, reports/netlist/Innovus DB exported. |
| 4 | **RTL + power-first optimization for stable throughput.** Use Joules hierarchy/activity to locate waste, make one RTL low-power change at a time, preserve the existing baseline interface and retain throughput-cycle evidence. | **200 MHz ACCEPTED; 250 MHz v4 PENDING.** V1/v2/v3 have only `+6.4/+0.6/+13.7 ps` WNS. V3 removes CPU/JALR as bottleneck; DMA configuration-snapshot v4 passes Xcelium and awaits user-run Genus. |
| 5 | **Post-route high-throughput and low-power evidence.** Complete route, post-route STA and SPEF. Run identical ECO/PERF secure packet workloads with matched SAIF/VCD. Report dynamic, leakage, total power, energy/packet, throughput and timing separately. | **5A ACCEPTED AT 200 MHz; 250-MHz v1/v2 SCREEN COMPLETE; 5B HELD FOR CANDIDATE SELECTION.** V2 dynamic energy is `0.403380 uJ`, 0.024% worse than v1. Innovus waits for the v3 timing decision, otherwise uses the accepted 200-MHz DB. |
| 6 | **Final claim package.** Reproducible archive for baseline and accepted optimization: RTL revision, scripts, PDK/PVT provenance, activity, reports, waveforms, timing/area/power tables, throughput formula, and limitations. | **PARTIAL.** Provenance/report structure and first baseline summary exist; final post-route and matched-workload evidence is missing. |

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
The active H3 top is still single-clock; the draft inferred-ICG run is on hold
until the CPU/crypto/peripheral/AON partition and wake handshake are agreed.
This does not block the current SRAM-port ICG candidate: it gates only a macro
port when that same port CE is inactive and creates no architectural clock
domain or wake protocol.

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
