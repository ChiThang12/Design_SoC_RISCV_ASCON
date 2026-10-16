# Run 04: Cache-Line RAM And 10-Job FPGA Evaluation

## Configuration

| Item | Value |
| --- | --- |
| Run ID | `fpga_eval_20261011_linecache_10jobs` |
| Tool / device | Vivado 2021.2 / `xc7z020clg400-1` |
| Top / target | `h3_pynq_z2_top` / 100 MHz |
| Requested build jobs | 10 |
| Observed worker caps | synthesis 4; place/phys-opt/timing/DRC 10; route/bitgen 8 |
| Power method | Routed vectorless activity propagation |

## RTL Evaluated

`dcache_data_array` was reorganized from five independent combinational word
reads into a single `64 x 128-bit` cache-line store. The controller selects
the immediate CPU-hit line before slicing its requested word; flush, snoop,
and eviction keep their existing four-word interface. Vivado inferred
`RAM64X1D x 128`, and the cache-array hierarchy maps to 256 LUTRAMs with no
logic LUTs.

The same source passed `bash h3_core/scripts/run_phase0_regression.sh`, the
direct dcache test (`59 PASS, 0 FAIL`), ASCON/DMA (`76 PASS, 0 FAIL`), and
DMA stress through 8 KiB before implementation.

## Result

**FAIL for the 100 MHz PYNQ-Z2 demo target.** Route and bitstream generation
completed, but the build script correctly rejected the result because timing
is negative. Do not program this bitstream or use it for a PPA claim.

| Metric | Run 03 result | Run 02 reference |
| --- | ---: | ---: |
| WNS / TNS | -2.148 ns / -1190.752 ns | -2.664 ns / -2193.523 ns |
| Setup failing endpoints | 1,749 / 55,578 | 2,949 / 79,254 |
| WHS / THS | +0.041 ns / 0.000 ns | +0.012 ns / 0.000 ns |
| Worst registered data-path delay | 11.759 ns | 12.456 ns |
| Total / logic / LUTRAM | 23,689 / 21,239 / 2,450 | 28,467 / 26,273 / 2,194 |
| FFs / BRAM36 / DSP48 | 18,799 / 16 / 4 | 27,373 / 16 / 4 |
| Vectorless total / dynamic / static | 0.303 / 0.194 / 0.110 W | 0.332 / 0.222 / 0.110 W |

## Findings

1. The cache-line RAM change is real and effective: `data_array_inst` changed
   from 4,417 logic LUTs to 256 LUTRAMs. It reduces total logic LUT use by
   5,034 and improves WNS by 0.516 ns, but does not close 100 MHz.
2. The worst setup path is now ASCON controller to DMA control:
   `u_ascon/u_core_cpu/u_ctrl/FSM_sequential_state_reg[1]` to
   `u_ascon/u_dma/u_ctrl_fsm/rd_blocks_sent_reg[17]`. Its 11.759 ns delay has
   24 logic levels and 52.8% routing delay. The next RTL work is a registered
   DMA control boundary or counter/control-path pipeline, not further cache
   restructuring.
3. DMEM still has 20 `REQP-1839` async-control violations. The remaining
   sources are `dma_read_engine` ARADDR/ARVALID, the DMEM read-state and
   `burst_rd_last`, and crossbar read arbitration. The earlier synchronous
   write-address change was insufficient; all BRAM-address/control cones must
   be reset synchronously.
4. Routed peak congestion improved but is still material: east 90.07% and west
   88.24%. Methodology has 530 large setup violations, 484 distributed-RAM
   timing warnings, 16 BRAM timing advisories, and four unpipelined DSPs.
5. The power estimate falls by 29 mW versus Run 02, but it remains vectorless
   and warns about high-fanout reset activity. It is not an ECO/PERF or board
   power result.

## Evidence

- `timing_impl.rpt`
- `utilization_impl.rpt`
- `power_vectorless_impl.rpt`
- `drc_impl.rpt`
- `methodology_impl.rpt`
- `clock_networks_impl.rpt`
- `io_impl.rpt`
