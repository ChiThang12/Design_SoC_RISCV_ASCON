# H3 200-MHz iterative-four-round result

Date: 2026-10-15 ICT  
Run: `h3_200mhz_iter4_20261015_075246`  
Reference: `h3_sram_port_icg_20261014_190326` at 100 MHz

## Decision

Accept `h3_200mhz_iter4` as the pre-layout 200-MHz architecture candidate.
It closes 5-ns setup timing, removes the 12-round ASCON critical path,
preserves functional throughput cycles, reduces standard-cell area and lowers
dynamic energy per 1-KiB transaction. It is not signoff: post-place/CTS/route
timing, remaining design-rule repair and post-route power are still required.

## Genus timing and structure

| Metric | 100-MHz SRAM-ICG reference | 200-MHz iter4 | Change |
| --- | ---: | ---: | ---: |
| Clock period | 10.000 ns | 5.000 ns | 2x frequency |
| Setup WNS | +511.4 ps | +208.6 ps | PASS at 5 ns |
| TNS / violating paths | 0 / 0 | 0 / 0 | PASS |
| Critical-path owner | ASCON, 12 rounds | CPU forward/branch/hazard | ASCON bottleneck removed |
| Leaf instances | 136,250 | 91,655 | -32.73% |
| Sequential instances | 44,612 | 28,732 | -35.60% |
| Combinational instances | 91,638 | 62,923 | -31.34% |
| Cell area | 38,794,157.534 | 38,602,372.826 | -0.494% |
| Standard-cell area excluding SRAM macros | 530,333.927 | 338,549.219 | -36.16% |

The small total-area percentage is expected because the 72 SRAM macros occupy
about 38.264 million square micrometres in the physical-library area model.
The standard-cell reduction captures both four-round reuse and removal of the
simulation-sized UART RX FIFO.

Structural gates:

- exactly four mapped `ASCON_ROUND_COMB` hierarchy instances;
- UART RX FIFO depth 64 and default baud divider 1735;
- 20 `MEM1_256X32`, 4 `MEM2_512X32`, 48 `MEM2_4096X32` = 72 SRAM macros;
- 32 `TLATNCAX2` SRAM-port ICG cells;
- no `MEM2_1024X32` instances;
- no unresolved references or empty modules.

The new worst setup path is entirely inside CPU0, from `mem_wb_reg` through
forwarding, unsigned comparison, branch and hazard/flush logic to `id_ex_reg`.
Arrival is approximately 4.638 ns, setup plus uncertainty requires 4.900 ns,
and reported slack is about +0.209 ns. This path, not ASCON, is the next
frequency-margin bottleneck.

## Remaining pre-layout design rules

| Rule | 100-MHz reference | 200-MHz iter4 |
| --- | ---: | ---: |
| Max transition violation total | 5,519 | 236 |
| Max capacitance violation total | 552 | 552 |
| Max fanout violation total | 289 | 340 |

Transition violations improve sharply. The remaining capacitance report is
dominated by a UART-boot-to-IMEM address net and repeated macro sinks. Fanout
violations are mainly CPU decode/ALU control nets. These require placement and
buffering review; the run is timing-valid but not physical/signoff clean.

## Active-DMA power and energy

Both measurements use one passing 1-KiB encrypt active window, identical
`1,158` event cycles and the matching Genus DB for each revision. UART transfer
time is excluded.

| Metric | 100 MHz | 200 MHz iter4 | Change |
| --- | ---: | ---: | ---: |
| Window | 11.590 us | 5.795 us | -50.0% |
| Throughput | 0.70743 Gbit/s | 1.41485 Gbit/s | +100% |
| Internal power | 45.6181 mW | 66.5942 mW |  |
| Switching power | 2.74642 mW | 3.08923 mW |  |
| Dynamic power | 48.3645 mW | 69.6834 mW | +44.08% |
| Dynamic energy / transaction | 0.560545 uJ | 0.403815 uJ | **-27.96%** |
| Dynamic energy / bit | 68.426 pJ/bit | 49.294 pJ/bit | **-27.96%** |
| Reported total power | 7.24843 W | 7.26973 W | +0.294% |
| Reported total energy / transaction | 84.0093 uJ | 42.1281 uJ | -49.85% |
| Total throughput/W | 0.09760 | 0.19462 Gbit/s/W | **+99.41%** |
| Dynamic-only throughput/W | 14.627 | 20.304 Gbit/s/W | **+38.81%** |

The correct low-power conclusion is energy-based: instantaneous dynamic power
rises at twice the clock, but the transaction finishes in half the time and
uses 27.96% less dynamic energy. The total-energy and total-throughput/W rows
are retained for arithmetic completeness but are dominated by the placeholder
7.2-W SRAM leakage model; they are not silicon-power claims.

Joules annotation is 99.39% for flop outputs but only 3.22% for SRAM outputs;
all 32 architectural ICG outputs are unasserted and handled through propagated
activity. Therefore this is strong relative pre-layout screening, not power
signoff.

## Tool and collateral limitations

- Genus DB version is `23.10-p004_1`; Joules is `23.10-p104_1` and emits a
  database-version warning, though DB load, activity mapping and power
  computation complete successfully.
- SRAM Liberty max/min files and leakage values remain placeholder-quality.
- The SRAM Liberty `memory().address_width` metadata mismatch is unchanged;
  actual bus/pin binding succeeds in Genus.
- Genus uses global interconnect estimation. Post-route SPEF can consume the
  +208.6-ps setup margin.
- All 176 mapped standard-cell masters and all instantiated SRAM masters have
  LEF definitions. However, the generated MMMC uses the slow/max library for
  both early and late timing; correct the Innovus hold view to fast/early
  before reporting hold closure. See `reports/H3_INNOVUS_PREFLIGHT_20261015.md`.

## Next gate

Do not make another RTL architecture change before physical feedback. Import
this exact DB into Innovus, complete floorplan/place/CTS, repair fanout and
capacitance, and verify setup/hold and all 32 gated macro-clock branches. Then
route, extract SPEF and repeat the same 1-KiB activity measurement. If timing
fails after placement, optimize the CPU forwarding/branch/hazard path rather
than adding more ASCON pipeline stages.
