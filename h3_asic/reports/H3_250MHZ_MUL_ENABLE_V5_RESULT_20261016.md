# H3 250-MHz multiplier-enable v5 result — 2026-10-16

## Decision

**Reject v5 as a 250-MHz physical-design master because timing margin is only
`+25.3 ps`, below the required `+300 ps`. Retain its RTL improvements as the
base for v6.**

```text
Run: h3_250mhz_mul_enable_v5_20261016_112341
Clock: 4.000 ns
WNS: +25.3 ps
TNS: 0
Violating setup paths: 0
Cell area: 38,604,628.316 um2
Transition/capacitance/fanout violations: 369 / 552 / 204
SRAM macros: 72
Explicit TLATNCAX2 SRAM-port ICGs: 32
Unresolved/empty modules: 0 / 0
```

## Comparison

| Candidate | WNS | Cell area | Transition | Capacitance | Fanout | Decision |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| Accepted 200 MHz | +208.6 ps at 5 ns | 38,602,372.826 | 236 | 552 | 340 | PD fallback |
| 250 MHz v4 | +3.2 ps | 38,604,682.010 | 364 | 552 | 177 | Reject |
| 250 MHz v5 | +25.3 ps | 38,604,628.316 | 369 | 552 | 204 | Reject margin; retain RTL |

V5 gains `22.1 ps` over v4 and slightly reduces cell area, proving that the
multiplier dispatch/operand-enable RTL change is effective. It does not create
the required pre-layout reserve, and transition/fanout DRC counts regress
slightly versus v4.

## Critical-path movement

The v4 CPU forwarding/branch/hazard-to-multiplier endpoint is no longer the
worst path. The v5 worst path is:

```text
u_ascon/u_slave/reg_atu_window_reg[5]
  -> u_dma/u_atu window compare and base/address arithmetic
  -> u_dma/u_rd_engine/M_AXI_ARADDR_reg[30]/D
```

Arrival is approximately `3.813 ns`; setup plus `0.100 ns` uncertainty leaves
`25.3 ps`. This movement confirms the CPU multiplier repair worked and points
to transaction-boundary ATU source-address capture as the next isolated RTL
experiment.

## Power interpretation

The Genus vectorless report is not used for acceptance. It reports
approximately `7.393 W`, dominated by the known placeholder SRAM models
(`7.2 W` modeled leakage). Joules is intentionally skipped because v5 fails
the `+300 ps` timing-margin gate.

## V6 action

V6 captures the translated payload source address only on `dma_start`. The AD
address is already captured by the control FSM, and the write engine already
captures translated `dst_addr` on the same start edge. This cuts the reported
ATU-to-AXI-read path without adding a transaction cycle and holds the source
stable against in-flight register updates. Corrected v6 passes whole-SoC
Verilator, 250-MHz firmware DMA at the unchanged 1,158 cycles, the 14-group
server regression, and the dedicated non-zero-ATU DMA regression at 76/76.
