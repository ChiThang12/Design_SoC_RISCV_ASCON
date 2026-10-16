# H3 cache-prune candidate — Genus and Joules result

Date: 2026-10-14 ICT  
Run: `h3_cache_prune_20261014_154336`  
Decision: **accept as the new single-core structural baseline; absolute SRAM
power remains unqualified**

## Functional and structural gates

- Local Verilator full-SoC UART packet regression: PASS.
- Server Xcelium matched ECO and PERF packet profiles: PASS.
- ECO simulation finish: `648.375 us`; PERF: `648.535 us`, matching the
  established profile behavior.
- Final netlist macro count: 20 `MEM1_256X32`, four `MEM2_512X32`, zero
  `MEM2_1024X32`, and 48 `MEM2_4096X32`: **72 total**.
- Removed hardware: CPU0 I-cache, CPU1 I-cache and CPU1 D-cache, all disabled
  by the immutable canonical parameters `USE_ICACHE=0`, `ENABLE_CPU1=0`.

## Genus comparison

Reference is the accepted area-safe `h3_authstage_512_20261014_131440` run so
both designs use four 512-word auth-stage macros.

| Metric | authstage-512 | cache-prune | Delta |
| --- | ---: | ---: | ---: |
| Setup WNS | +511.4 ps | +511.4 ps | 0 ps |
| TNS / violating paths | 0 / 0 | 0 / 0 | unchanged |
| Leaf instances | 137,804 | 136,214 | -1,590 |
| Sequential instances | 45,124 | 44,580 | -544 |
| Combinational instances | 92,680 | 91,634 | -1,046 |
| Cell area | 40,164,877.204 | 38,793,973.196 um2 | **-1,370,904.008 um2 (-3.413%)** |
| Max-transition violations | 5,575 | 5,575 | unchanged |
| Max-capacitance violations | 552 | 552 | unchanged |
| Max-fanout violations | 291 | 287 | -4 |

No unresolved reference or empty module exists. The persistent design-rule
violations belong to the unchanged low-effort baseline condition; cache
pruning does not worsen them. They remain open for later physical/timing
closure and are not waived.

## Matched Joules result

Both profiles use candidate Xcelium VCDs and the new Genus DB. Values are
pre-layout average power from the Liberty views embedded in the DB.

| Metric | baseline ECO | candidate ECO | baseline PERF | candidate PERF |
| --- | ---: | ---: | ---: | ---: |
| Leakage | 10.000068 W | 7.200067 W | 10.000068 W | 7.200067 W |
| Internal | 0.746069 W | 0.745785 W | 0.745926 W | 0.745641 W |
| Switching | 0.235455 mW | 0.234160 mW | 0.277873 mW | 0.276236 mW |
| Total | 10.7464 W | 7.94609 W | 10.7463 W | 7.94599 W |
| Dynamic delta | - | **-285.295 uW** | - | **-286.637 uW** |

For the fixed 50,000-cycle/500-us observation window:

| Energy metric | candidate ECO | candidate PERF | ECO - PERF |
| --- | ---: | ---: | ---: |
| Modeled total energy/window | 3.973045 mJ | 3.972995 mJ | +0.050 uJ |
| Dynamic energy/window | 373.009580 uJ | 372.958618 uJ | +0.050962 uJ |

The candidate reduces dynamic energy by about `0.143 uJ/window` versus the
corresponding baseline profile. ECO still consumes about `0.051 uJ` more than
PERF, so the present WFI/POWER_MODE policy remains rejected as a low-power
mechanism.

## Power-model qualification

The apparent `2.8 W` leakage reduction is mathematically exact because every
SRAM type declares `cell_leakage_power=100` with a `1mW` unit. Max/min SRAM
files are byte-identical at `1.08 V / 125 C`, independent of capacity, and
contain no sleep/retention/shutdown pins. Therefore:

- removal of 28 physical macro instances is valid;
- the area reduction and functional/timing preservation are valid pre-layout
  evidence;
- the absolute 10 W -> 7.2 W SRAM leakage is a collateral artifact and must
  not be presented as silicon power;
- logic dynamic comparison is useful as screening evidence, subject to the
  common RTLStim2Gate annotation warning and Genus/Joules patch mismatch;
- final power requires characterized SRAM views and routed parasitics.

The hierarchy also shows generic memory internal power dominates: IMEM about
`446.9 mW`, DMEM about `215.9 mW`, and auth-stage SRAM about `61.7 mW`.
Among standard-cell logic, the 2048-entry UART RX FIFO is approximately
`9.1 mW`; CPU0 is `1.82 mW`, and the ASCON core (excluding DMA SRAM) is below
`1 mW` in this mostly-idle one-packet window.

## Next measurement decision

Do not optimize ASCON from this mostly-idle UART profile alone. First create a
sustained active DMA/ASCON activity window (1--8 KiB, deterministic cycle
boundaries) and profile the candidate baseline. Then choose one mechanism:

1. ASCON operand isolation if permutation glitch/switching is visible during
   active work;
2. UART FIFO clock-enable/memory architecture for system idle power;
3. AON/ICG only after the wake/reset domain contract is complete.

Each mechanism remains a separate candidate and requires regression, a
user-run Genus gate, and matched Joules comparison.
