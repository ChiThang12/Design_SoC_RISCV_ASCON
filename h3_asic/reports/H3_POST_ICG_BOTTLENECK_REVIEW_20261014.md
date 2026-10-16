# H3 post-ICG bottleneck review

Date: 2026-10-14 ICT  
Accepted pre-layout reference: `h3_sram_port_icg_20261014_190326`

## Decision

Do not add global inferred clock gating, AON domain gating or ASCON pipeline
changes yet. The next isolated RTL/configuration candidate is `asic_mode0`:
make hardware mode the canonical `h3_soc_top` default so ASIC synthesis uses a
64-byte UART RX FIFO instead of the simulation-only 2,048-byte FIFO.

All H3 firmware testbenches already instantiate `.SIM_MODE(1)` explicitly,
and the PYNQ hardware wrapper explicitly uses `.SIM_MODE(0)`. Therefore the
default change does not alter simulation acceleration or the established FPGA
hardware configuration.

## Power hotspots after SRAM-port ICG

Joules on the accepted netlist reports the following internal-power hotspots.

| Hierarchy | Active DMA | ECO fixed50k | Observation |
| --- | ---: | ---: | --- |
| UART total | 12.599 mW | 9.729 mW | Dominated by RX FIFO |
| UART RX FIFO | 11.757 mW | 9.082 mW | 33,255 cells from depth 2,048 |
| IMEM hierarchy | 8.937 mW | 7.748 mW | Residual SRAM model/ICG activity |
| DMEM hierarchy | approximately 7.207 mW | 11.266 mW | Workload-dependent memory activity |
| ASCON total | 11.119 mW | 7.225 mW | Includes DMA and core |
| ASCON permutation | 3.644 mW | below 0.983 mW core total | Active-throughput hotspot, not idle priority |
| DMA read/write FIFOs | 5.012 mW combined | low activity | Required for current throughput |

The synthesized RX FIFO depth comes from:

```verilog
.RX_FIFO_DEPTH(SIM_MODE ? 2048 : 64)
```

The previous ASIC runs elaborated the top with its old default
`SIM_MODE=1`. This is a configuration error: the 2,048-byte queue exists only
to prevent artificial overflow in accelerated UART simulation. Correcting it
should remove most of the RX FIFO's 33,255 cells and its clock/internal power
without affecting ASCON or DMA active cycles.

## Throughput and timing bottleneck

The current setup-critical path traverses the 12-round combinational ASCON
permutation. At 100 MHz it still closes with WNS `+511.4 ps`, but it is the
frequency ceiling. Raising clock frequency substantially would require
round-pipeline or iterative-architecture work and would change latency, area
and power. It is not justified while 100-MHz throughput is stable at 1,158
cycles per 1-KiB active window (`707.43 Mbit/s`).

DMA FIFO-depth reduction has already failed functional/throughput tests above
1 KiB, so it must not be retried as the next power optimization. ASCON operand
isolation has only a few-mW active-window opportunity and comes after removal
of the much larger simulation-only UART structure.

## Acceptance gate for `asic_mode0`

Before Genus:

- full-SoC Xcelium encrypt/decrypt/tamper regression: **PASS**, with the same
  1,158 active cycles and `4.581855--4.593445 ms` power VCD interval;
- simulation testbenches remain explicitly `SIM_MODE=1`;
- hardware wrappers remain explicitly `SIM_MODE=0`.

After the user-run Genus:

- 72 SRAM macros and 32 `TLATNCAX2` cells remain;
- UART RX FIFO is depth 64 and its hierarchy cell count falls materially;
- WNS is non-negative, TNS is zero and 1,158-cycle DMA behavior is unchanged;
- area/DRC and Joules active-DMA/fixed50k deltas are compared against
  `h3_sram_port_icg_20261014_190326`.

Only after this isolated candidate is accepted should physical design start.
The next independent RTL study after PD confirmation is ASCON operand
isolation; architectural AON clock domains remain on hold until wake/reset and
scan ownership are defined.
