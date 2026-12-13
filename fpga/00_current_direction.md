# 00 - Current Direction

> **Legacy planning note:** this file predates the canonical `h3_core` tree.
> Use `docs/00_PROJECT_SOURCE_OF_TRUTH.md` and `h3_core/README.md` for the
> active implementation. The content below is retained as historical demo
> intent and must not override the current source/file list.

## Selected RTL Target

Use the reduced H3 SoC:

```text
`h3_core/rtl/h3_soc_top.v`
```

Reason: the current competition demo should make the CPU + ASCON story easy to
understand. The full root-level SoC has more peripherals and integration
surface, but that can distract from the H3 contribution.

## Current Project Position

H3 is a smart-city secure gateway demo using a multi-context ASCON accelerator.
The core claim is not that the ASCON permutation itself is faster. The claim is
that H3 reduces secure-session switching overhead and provides a practical
memory-to-memory accelerator path for multi-sensor workloads.

The current FPGA direction is:

- PYNQ-Z2 board
- external USB-UART connected through PMOD
- 100 MHz first performance gate; 150 MHz current FPGA release target
- 2 contexts first, 4 contexts later if time allows
- same bitstream for Mode A/B; comparison changes firmware/mode, not hardware
- MCU measurement is phase 2 after board bring-up and ASCON KAT are stable

## Claims To Preserve

The final report/demo should preserve these claims:

1. Multi-context `CONTEXT_SEL` reduces context-control overhead by about 12x.
2. DMA/core pipeline reaches about 3 Gbps in RTL simulation for large payloads.
3. Decrypt path is fail-closed under tag mismatch.
4. Smart-city sensor groups map naturally to different security contexts.
5. Historical dual-core/coherent results may support background context, but
   they are not the active board architecture or a current board claim.

## Claims To Avoid Until Measured

Do not claim these until board evidence exists:

- FPGA measured throughput
- FPGA measured power
- FPGA timing/Fmax
- production-ready bootloader
- standards-complete external certification
- 4-context RTL if only 2 contexts are implemented

## Immediate Definition Of Done

The immediate milestone is complete when all three are true:

1. PYNQ-Z2 bitstream is generated from the H3 source tree.
2. Board prints `HELLO` or `PASS` through external USB-UART.
3. The build/run steps are documented and repeatable.

The next milestone is fixed ASCON KAT `PASS` on board.
