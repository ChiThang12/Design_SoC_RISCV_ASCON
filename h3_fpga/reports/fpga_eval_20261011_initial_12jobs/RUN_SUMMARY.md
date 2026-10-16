# Run 01: Initial FPGA Evaluation

## Configuration

| Item | Value |
| --- | --- |
| Run ID | `fpga_eval_20261011_initial_12jobs` |
| Tool | Vivado 2021.2 |
| Device | `xc7z020clg400-1` (PYNQ-Z2) |
| Top | `h3_pynq_z2_top` |
| Clock target | 100 MHz (`h3_clk_100mhz`, 10.000 ns) |
| Requested build jobs | 12 |
| Observed worker caps | synthesis 4; place/phys-opt/timing/DRC 12; route/bitgen 8 |
| Power method | Routed, vectorless activity propagation |

## Result

**FAIL for a 100 MHz board-demo claim.** Implementation and bitstream
generation completed, but timing closure failed and synthesis found critical
multi-driver warnings. The generated bitstream must not be programmed for the
competition demo.

| Metric | Result |
| --- | ---: |
| WNS | -1.453 ns |
| TNS | -647.411 ns |
| Setup failing endpoints | 1,233 / 39,694 |
| WHS / THS | +0.008 ns / 0.000 ns |
| Worst registered data-path delay | 11.428 ns |
| Timing-derived upper bound | about 87.5 MHz |
| Total LUTs | 22,917 |
| Logic LUTs | 20,723 / 53,200 (38.95%) |
| FFs | 18,927 / 106,400 (17.79%) |
| BRAM36 | 16 / 140 (11.43%) |
| DSP48 | 4 / 220 (1.82%) |
| Vectorless total on-chip estimate | 0.298 W |
| Vectorless dynamic estimate | 0.188 W |
| Vectorless static estimate | 0.110 W |

## Findings

1. `dcache_data_array.v` used separate reset and write processes for the same
   `data_array`. Vivado reported multi-driven nets and discarded a driver.
   This is a functional synthesis blocker. It is fixed in the source tree
   before Run 02.
2. The worst setup path is CPU EX/MEM to LSU result data. About 68% of its
   11.428 ns delay is routing, so simply relaxing the XDC would hide a real
   architecture/placement problem.
3. DRC reports 20 RAMB36 asynchronous-control warnings in DMEM. These can
   cause undefined BRAM behavior when reset is asserted and must be resolved
   before a final board claim.
4. The methodology report contains 850 warnings, including 147 large setup
   violations, 484 RAM inference warnings, and four unpipelined DSP warnings.
5. `report_power` has medium confidence and no SAIF/VCD. Its 0.298 W value is
   not valid for comparing ECO and PERF, and is not an external board-power
   measurement.

## Evidence

- `timing_impl.rpt`
- `utilization_impl.rpt`
- `power_vectorless_impl.rpt`
- `drc_impl.rpt`
- `methodology_impl.rpt`
- `io_impl.rpt`

