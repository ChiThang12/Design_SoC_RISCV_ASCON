# H3 Xcelium pre-CDC regression — 2026-10-16

## Result

The canonical H3 RTL and standalone AON/clock/reset controller pass the
server-side Xcelium gate.

```text
Tool: Xcelium 23.09-s001
Remote run: h3_asic/work/xrun_pre_cdc_20261016_095547
H3 test groups: 13/13 PASS
Standalone clk_reset_ctrl: 68/68 checks PASS
Overall: PASS
```

The reproducible launcher is
`h3_asic/scripts/run_xcelium_h3_pre_cdc_regression.csh`. Every test uses a
separate clean `xcelium.d` directory and log; the script does not invoke Genus.

## Passed H3 tests

| Test group | Evidence |
| --- | --- |
| Firmware NIST KAT | PASS |
| Firmware DMA at the 250-MHz simulation clock | 1-KiB encrypt/decrypt/tamper PASS |
| UART/context/power firmware | Context, crypto, tamper, power-mode, metrics and CRC rejection PASS |
| ASCON NIST boundaries | 74 PASS, 0 FAIL |
| DMA pipeline stress | 7 PASS, 0 FAIL |
| CPU JAL | PASS |
| CPU call/return | PASS |
| CPU call/return under fetch stalls | PASS |
| CPU WFI wake | PASS |
| Power manager | PASS |
| SoC power-control register map | PASS |
| Auth-stage ASIC SRAM macro contract | PASS |
| Multiplier-enable v5 | MUL/MULH, inactive operand hold and hold-blocked capture PASS |

## Standalone AON/ICG/reset result

The imported `clk_reset_ctrl` block passes 68/68 directed checks, including:

- POR, external reset, soft-reset stretch and glitch-free deassertion;
- `ndmreset` isolation of CPU/peripheral reset from fabric reset;
- core/peripheral clock gating and `test_en` bypass;
- AON clock operation while core and peripheral clocks are gated;
- AON reset preservation during soft reset;
- peripheral wake request, gated-clock restart and wake acknowledgement.

## Exact scope and limitation

This is a **pre-CDC functional gate**, not integrated CDC closure.
`h3_soc_top` currently has one external clock and still connects CPU, DMA,
ASCON and peripherals to that clock. `uart_top.clk_aon` is also tied to the
same top-level clock, and the standalone `clk_reset_ctrl` is not instantiated
in the canonical H3 hierarchy. Therefore this run proves:

1. the present single-clock SoC remains functionally correct;
2. the reusable AON/ICG/reset block works by itself;
3. multiplier-enable v5 does not break directed or system regressions.

It does **not** prove synchronizer correctness, asynchronous FIFO behavior,
reset-domain crossing, CDC constraints, or STA between real CPU/AON/peripheral
domains.

## Item-11 integration gate

Before claiming multi-clock/AON completion:

1. freeze the domain partition and clock ratios: performance domain
   (CPU/interconnect/DMA/ASCON), peripheral domain, and AON domain;
2. instantiate `clk_reset_ctrl` in an H3 integration wrapper, preserving the
   current single-clock top as the accepted 200-MHz fallback;
3. add two-flop synchronizers for level controls, toggle or request/ack
   handshakes for pulses, and asynchronous FIFOs for multi-bit streaming data;
4. synchronize reset deassertion independently in every generated domain;
5. add Xcelium tests with non-integer clock ratios, phase offsets, random
   backpressure, gate/wake cycles and reset during traffic;
6. run structural CDC/RDC analysis and define generated-clock/false-path
   constraints before any new Genus or Innovus claim;
7. only then prepare a new synthesis candidate. Per project policy, Genus is
   user-launched after the script is reviewed.

The next synthesis gate remains multiplier-enable v5. It must achieve WNS at
least `+0.3 ns`, TNS zero, retain 72 SRAM macros and 32 explicit SRAM-port
ICGs, and keep the 1,158-cycle DMA contract before it can replace the accepted
200-MHz physical-design fallback.
