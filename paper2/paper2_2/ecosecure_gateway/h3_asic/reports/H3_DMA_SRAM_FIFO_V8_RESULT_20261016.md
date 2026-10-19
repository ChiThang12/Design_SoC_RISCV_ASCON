# H3 DMA SRAM-FIFO v8 — Genus and Joules Result

Date: 2026-10-16 ICT

## Decision

V8 is functionally and structurally valid, retains the 250-MHz timing
direction, and reduces matched whole-SoC dynamic energy by **1.292%**.
However, it does **not** achieve the intended FIFO-local power reduction:
the available 512×32 macros are substantially oversized for the logical
64/128-entry FIFOs, and their internal power raises FIFO dynamic by 19.44%.

Therefore, retain v8 as an evaluated **area/cell-count and small system-dynamic
improvement**, but do not promote it as the main low-power architecture or use
its total-power number as a silicon claim. V7 remains the timing/PD reference
until a smaller characterized memory macro, an appropriately banked storage
organization, or a higher-impact DMA-dataflow optimization is available.

## Genus v8

Run: `h3_250mhz_dma_sram_fifo_v8_20261016_210747`

| Metric | V7 | V8 | Change |
| --- | ---: | ---: | ---: |
| WNS / TNS | +44.4 ps / 0 | **+44.4 ps / 0** | unchanged |
| Critical path | CPU WB → ALU SUB → EX/MEM | same | FIFO is not critical |
| Leaf instances | 92,313 | **70,043** | -24.12% |
| Sequential instances | 28,834 | **16,688** | -42.13% |
| Cell area | 38,605,176.884 um2 | **39,126,943.514 um2** | +1.3515% |
| SRAM macros | 72 | **76** | +4 `MEM2_512X32` |
| Explicit ICGs | 32 | **40** | +8 |
| Unresolved / empty modules | 0 / 0 | **0 / 0** | clean |

The mapping is exactly the intended one: two 512×32 macros per 64-bit FIFO,
four new macros total. The roughly 22,270 removed leaf cells confirm that
Genus did not retain the original FIFO register arrays.

## Matched active-DMA Joules result

Both versions use a passing 1-KiB firmware DMA VCD with the same 4.636-us,
1,158-cycle active transaction at 250 MHz.

| Metric | V7 | V8 | Change |
| --- | ---: | ---: | ---: |
| Internal power | 83.42680 mW | 86.04820 mW | +3.142% |
| Switching power | 3.74757 mW | 3.59801 mW | -3.991% |
| Dynamic power | 87.17437 mW | **86.04820 mW** | **-1.292%** |
| Dynamic energy / transaction | 0.404140 uJ | **0.398919 uJ** | **-1.292%** |
| Dynamic energy / bit | 49.334 pJ/bit | **48.696 pJ/bit** | -1.292% |
| Throughput | 1.76857 Gbit/s | **1.76857 Gbit/s** | unchanged |

The reported total power increases from 7.28722 W to 7.68968 W (+5.523%) only
because the uncharacterized SRAM Liberty assigns another fixed 0.4 W leakage
to four added macros. This is a known collateral artifact, not a valid silicon
leakage comparison.

## Why this is not the next main low-power solution

The deep hierarchy shows that the local target moved in the wrong direction:

| FIFO dynamic power | V7 register storage | V8 SRAM storage | Change |
| --- | ---: | ---: | ---: |
| WR FIFO | 8.557 mW | 10.124 mW | +18.32% |
| RD FIFO | 4.197 mW | 5.108 mW | +21.73% |
| Combined | 12.754 mW | 15.232 mW | +19.44% |

The SoC-level dynamic reduction comes from removing a large register bank
from the global register-power category, but it is only 1.292% and costs
1.3515% more reported area. The compiler macro is 512 words deep while the
logical FIFOs use only 64 and 128 words. It is an inefficient capacity match.

## Next action

1. Preserve v7 as timing/PD reference and preserve v8 evidence as an
   evaluated alternative.
2. Do not run a v9 that merely changes FIFO depth; prior 2--8 KiB testing
   already rejects that route.
3. Ask the PDK/library owner whether 64×64, 128×64, 128×32, or smaller
   low-power SRAM macros exist with characterized dynamic/leakage modes.
4. In parallel, target the DMA control/data protocol: eliminate unnecessary
   writes/readbacks or data movement, rather than replacing the storage cell
   alone. Measure each change against the same VCD and 1,158-cycle contract.
5. Keep AON/WFI/domain gating as a separate idle-energy experiment.

## Evidence paths

```text
h3_asic/work/runs/h3_250mhz_dma_sram_fifo_v8_20261016_210747/
  reports/{qor,timing,area,power,check_design_unresolved}.rpt
  joules/h3_dma_active_1024_250mhz_dma_sram_fifo_v8.power.vcd/
  joules_dma_deep/h3_dma_active_1024_250mhz_dma_sram_fifo_v8/
```
