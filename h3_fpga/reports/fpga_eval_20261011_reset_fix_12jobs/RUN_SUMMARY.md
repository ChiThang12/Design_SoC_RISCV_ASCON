# Run 02: Cache Multi-Driver Fix Evaluation

## Configuration

| Item | Value |
| --- | --- |
| Run ID | `fpga_eval_20261011_reset_fix_12jobs` |
| Tool / device | Vivado 2021.2 / `xc7z020clg400-1` |
| Top / target | `h3_pynq_z2_top` / 100 MHz |
| Requested build jobs | 12 |
| Observed worker caps | synthesis 4; place/phys-opt/timing/DRC 12; route/bitgen 8 |
| Power method | Routed vectorless activity propagation |

## Result

**FAIL for the 100 MHz PYNQ-Z2 demo target.** The cache multi-driver error
from Run 01 is absent in synthesis, and implementation routed fully. Timing
nevertheless regressed due to the resulting full cache logic and congestion.
Do not program or use the generated bitstream for a PPA or competition claim.

| Metric | Result |
| --- | ---: |
| WNS / TNS | -2.664 ns / -2193.523 ns |
| Setup failing endpoints | 2,949 / 79,254 |
| WHS / THS | +0.012 ns / 0.000 ns |
| Worst registered data-path delay | 12.456 ns |
| Timing-derived upper bound | about 80.3 MHz |
| Total LUTs | 28,467 |
| Logic LUTs | 26,273 / 53,200 (49.39%) |
| FFs | 27,373 / 106,400 (25.73%) |
| BRAM36 / DSP48 | 16 / 4 |
| Vectorless total / dynamic / static | 0.332 W / 0.222 W / 0.110 W |

## Findings

1. The fixed cache array produces no multi-driver error, but its five
   combinational read views prevent RAM inference. The cache data path is a
   mux-heavy fabric and dominates the worst path.
2. Worst setup is CPU EX/MEM to LSU data result: 12.456 ns, including 8.500 ns
   routing (68.2%) across 17 logic levels. This needs an RTL pipeline or a
   cache-interface redesign, not an XDC relaxation.
3. Route completed but reported severe local congestion: peak north 96.17%,
   south 90.99%, east 89.04%, west 86.42%.
4. DRC still has 20 `REQP-1839` asynchronous-control violations from reset
   registers driving DMEM BRAM address/control pins. These are a functional
   board-risk and must be fixed before programming a final image.
5. Methodology reports 991 large setup violations, 484 distributed-RAM timing
   warnings, and four unpipelined DSP multiplier warnings. The power report
   itself warns that high-fanout reset activity makes vectorless power less
   reliable.

## Evidence

- `timing_impl.rpt`
- `utilization_impl.rpt`
- `power_vectorless_impl.rpt`
- `drc_impl.rpt`
- `methodology_impl.rpt`
- `clock_networks_impl.rpt`
- `io_impl.rpt`
