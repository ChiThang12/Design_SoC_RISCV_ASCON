# H3 Core

`rtl/` is the canonical, flat Verilog source set for the H3 EcoSecure
gateway. It is the only RTL directory used by the final PYNQ-Z2 build.

## Architecture

`h3_soc_top` contains one active RISC-V CPU by default, cache/interconnect,
IMEM/DMEM, CLINT, one UART, and the 2-context ASCON DMA IP. `ENABLE_CPU1`
remains a compatibility parameter, but the PYNQ-Z2 gateway ties it to `0`.
The previous dual-core source remains outside this tree as legacy evidence and
is not in the final file list.

UART RX exposes a FIFO-level wake signal for WFI; it is separate from the
interrupt trap path. Firmware executes `WFI` in ECO only while RX is empty,
wakes on a sensor frame, starts ASCON DMA, then returns to `WFI`. PERF polls
the same UART status. This is an FPGA-measurable activity-reduction path; it
does not implement or claim ASIC/FPGA clock gating or voltage scaling.

## Build Inputs

- RTL list: `filelists/h3_core_rtl.f`
- synthesis top: `h3_soc_top`
- board wrapper: `../h3_fpga/rtl/h3_pynq_z2_top.v`

The file list deliberately excludes testbenches, historical wrapper tops, and
duplicate legacy RTL variants.
