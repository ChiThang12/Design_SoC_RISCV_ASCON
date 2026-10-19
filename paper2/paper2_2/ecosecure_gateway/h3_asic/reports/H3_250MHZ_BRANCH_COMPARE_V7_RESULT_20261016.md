# H3 250-MHz Branch-Compare v7 Result and Power Direction

Date: 2026-10-16 ICT

## Decision

The physical-design engineer accepts the current 250-MHz pre-layout timing as
sufficient for the project direction. RTL timing micro-optimization stops at
v7; subsequent work focuses on measured power and the data-movement
architecture. This is a PD planning decision, not post-route signoff.

## Genus v7

Run: `h3_250mhz_branch_compare_v7_20261016_184228`

| Metric | V6 | V7 | Change |
| --- | ---: | ---: | ---: |
| WNS / TNS | +37.3 ps / 0 | **+44.4 ps / 0** | +7.1 ps |
| Critical path | WB → unsigned branch → IFU PC | WB → ALU SUB → EX/MEM | Branch path removed |
| Cell area | 38,604,794.870 um2 | 38,605,176.884 um2 | +382.014 um2 (0.0010%) |
| Transition violations | 257 | 241 | -16 |
| Capacitance violations | 552 | 552 | 0 |
| Fanout violations | 207 | 173 | -34 |
| SRAM macros | 72 | 72 | unchanged |
| Explicit SRAM-port ICGs | 32 | 32 | unchanged |
| Unresolved / empty modules | 0 / 0 | 0 / 0 | unchanged |

The branch fast path achieved its purpose: branch redirect is no longer the
critical path. Do not create a v8 timing-only RTL experiment unless post-route
STA identifies a new physical failure.

## Matched Joules active-DMA result

Inputs are the v7 Genus DB and passing 1-KiB DMA encrypt/decrypt/tamper VCD.
The trimmed measurement window is `4.636 us`, exactly 1,158 cycles at
250 MHz; throughput remains `1.76857 Gbit/s`.

| Metric | 250-MHz v1 | V7 | Change |
| --- | ---: | ---: | ---: |
| Internal power | 83.23010 mW | 83.42680 mW | +0.236% |
| Switching power | 3.75942 mW | 3.74757 mW | -0.315% |
| Dynamic power | 86.98952 mW | 87.17437 mW | +0.213% |
| Dynamic energy / 1-KiB transaction | 0.403283 uJ | **0.404140 uJ** | +0.213% |
| Dynamic energy / bit | 49.229 pJ/bit | **49.334 pJ/bit** | +0.213% |

This is power-neutral for practical purposes: v7 is retained because it is
functionally clean and PD-approved for timing, not because it lowers active
energy. Reported total power (`7.28722 W`) and leakage (`7.20004 W`) are not
silicon claims: placeholder SRAM Liberty leakage contributes 98.8% of total
power and SRAM-output annotation is only 3.22%.

## Where active dynamic energy is now spent

The v7 deep Joules profile identifies the following DMA hierarchy:

| Block | Dynamic power | Decision |
| --- | ---: | --- |
| Write FIFO | 8.557 mW | Primary active-power target |
| Read FIFO | 4.197 mW | Primary active-power target |
| DMA control FSM excluding staging SRAM | 2.517 mW | Secondary target after FIFO study |
| Write engine | 0.623 mW | Do not optimize first |
| Read engine | 0.544 mW | Do not optimize first |
| Auth-stage SRAM | 0.018 mW dynamic; 0.400 W placeholder leakage | Requires memory/UPF collateral, not a small RTL enable edit |
| CPU0 total | 5.914 mW | Freeze CPU timing work; no branch-focused power candidate |

The current 64×64-bit read FIFO and 128×64-bit write FIFO are register-based
and represent 22,726 of the DMA leaf cells. Earlier depth-reduction trials
broke 2--8 KiB transfers, so capacity must remain unchanged.

## Main low-power plan

1. Preserve v7 as the 250-MHz functional/timing reference and start physical
   implementation only under PD ownership.
2. Study a **FIFO storage implementation** candidate: retain 64/128-beat
   capacity and interface semantics, but assess ASIC SRAM mapping or banking
   before altering RTL. This has the largest measured active-DMA opportunity.
3. In parallel, create a production representative idle-gap workload and
   evaluate an AON/WFI/domain-gating architecture separately. It targets idle
   energy, not the 1,158-cycle active DMA window.
4. Do not claim absolute SRAM leakage reduction without characterized macro
   power modes (sleep/retention/shutdown) and UPF/physical implementation.
5. Measure every accepted low-power candidate using the same 1-KiB active
   VCD, cycle count, payload/context schedule and Joules scope before any
   additional Genus run.

## Evidence

- Pre-Genus functional proof: `H3_250MHZ_BRANCH_COMPARE_V7_PREGENUS_20261016.md`.
- Joules active report:
  `h3_asic/work/runs/h3_250mhz_branch_compare_v7_20261016_184228/joules/h3_dma_active_1024_250mhz_branch_compare_v7.power.vcd/`.
- Deep DMA report:
  `h3_asic/work/runs/h3_250mhz_branch_compare_v7_20261016_184228/joules_dma_deep/h3_dma_active_1024_250mhz_branch_compare_v7/`.
