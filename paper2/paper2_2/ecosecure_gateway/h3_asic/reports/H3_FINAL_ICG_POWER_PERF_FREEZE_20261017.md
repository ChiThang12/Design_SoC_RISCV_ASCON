# H3 final RTL/synthesis power-performance freeze — 2026-10-17

Status: **canonical handoff candidate for PD. No further RTL or Genus
optimization is required before physical implementation.**

## Frozen configuration

| Item | Frozen choice |
| --- | --- |
| Top | `h3_soc_top` |
| Frequency target | 250 MHz / 4.000 ns |
| Canonical Genus run | `h3_250mhz_cpu_icg_stageb_20261017_081231` |
| CPU low-power feature | explicit CPU0 WFI ICG (`TLATNTSCAX2`) enabled |
| SRAM low-power feature | 40 explicit SRAM-port `TLATNCAX2` cells |
| Memory mapping | 76 SRAM macros (20 `MEM1_256X32`, 8 `MEM2_512X32`, 48 `MEM2_4096X32`) |
| Inferred global clock gating | disabled |
| Genus effort / CPUs | low / 1 |

## Acceptance evidence

| Area/timing/function metric | Result |
| --- | --- |
| Setup WNS / TNS / violating paths | `+18.9 ps` / `0` / `0` |
| Cell area / total area | `39,127,066.634 / 39,222,239.928 um2` |
| CPU-ICG functional regression | Xcelium 19/19 PASS |
| Active DMA firmware | encrypt/decrypt/tamper PASS |
| Active DMA transfer window | 1,158 cycles for 1 KiB |
| Throughput at 250 MHz | `1.768566 Gbit/s` |

Timing is accepted under the project decision that non-negative setup timing is
the RTL handoff criterion. PD owns margin recovery, CTS, physical DRC and
post-route STA. No new timing-only RTL experiments should be started unless PD
finds a physical issue that cannot be repaired downstream.

## Matched Joules evidence

All measurements use the frozen Genus database and an Xcelium VCD generated
from the same RTL configuration.

| Workload | Dynamic power | Energy | Meaning |
| --- | ---: | ---: | --- |
| 1-KiB active DMA, 4.636 us | `89.660390 mW` | `0.415666 uJ/packet` | Sustained secure-data performance cost |
| CPU ICG idle, 500 us | `28.098659 mW` SoC dynamic | `14.049329 uJ/window` | Low-power WFI state |
| Matched ungated idle, 500 us | `29.540688 mW` SoC dynamic | `14.770344 uJ/window` | Counterfactual reference |
| ICG idle saving | `1.442029 mW` / `4.8815%` SoC dynamic | `0.721015 uJ/window` | Measured system idle benefit |
| CPU0 idle saving | `1.441832 mW` / `98.2103%` CPU dynamic | `0.720916 uJ/window` | CPU clock stopped in WFI |

The active-DMA window preserves full throughput; CPU ICG is expected to help
only while the firmware is in WFI. It is therefore a complementary low-power
feature rather than an active-throughput tradeoff.

## Handoff constraints and limitations

1. Reported total power is not signoff power: placeholder SRAM Liberty leakage
   is about 7.6 W and dominates total power. PD/power signoff must replace it
   with characterized macro power data.
2. Joules treats the clock tree as ideal; CTS/post-route analysis must check
   ICG insertion, enable timing, test-enable/scan handling and generated-clock
   propagation.
3. The CPU-only ICG does not create a new asynchronous clock source. A future
   independent `clk_aon` requires dedicated CDC/RDC signoff; it is outside this
   frozen RTL handoff.

## Next owner actions

PD should import this exact run/netlist/SDC and perform floorplan, power-grid,
placement, CTS, route, SPEF extraction and post-route STA. Re-run Joules with
post-route parasitics and characterized SRAM power once those views exist.
