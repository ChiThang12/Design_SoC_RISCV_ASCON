# H3 250-MHz ATU source-snapshot v6 result — 2026-10-16

## Decision

**V6 fixes the targeted DMA ATU path but remains rejected as the 250-MHz
physical-design master.** WNS is `+37.3 ps`, below the required `+300 ps`
pre-layout margin. Keep the accepted 200-MHz database as the PD fallback.

The valid completed run is:

```text
h3_250mhz_atu_snapshot_v6_20261016_133220
```

The earlier `..._125132` directory has no final QoR report and is excluded.

## Genus result

```text
Clock period: 4.000 ns
WNS / TNS: +37.3 ps / 0
Violating setup paths: 0
Cell area: 38,604,794.870 um2
Total area: 38,733,768.707 um2
Transition/capacitance/fanout violations: 257 / 552 / 207
SRAM macros: 20 MEM1_256X32 + 4 MEM2_512X32 + 48 MEM2_4096X32 = 72
Explicit SRAM-port ICGs: 32 TLATNCAX2
Unresolved/empty modules: 0 / 0
```

## Comparison with v5

| Metric | V5 | V6 | Change |
| --- | ---: | ---: | ---: |
| WNS | +25.3 ps | +37.3 ps | +12.0 ps |
| Cell area | 38,604,628.316 | 38,604,794.870 | +166.554 um2 |
| Transition violations | 369 | 257 | -112 |
| Capacitance violations | 552 | 552 | 0 |
| Fanout violations | 204 | 207 | +3 |

The ATU-window-to-`M_AXI_ARADDR` path is no longer critical, so the source
snapshot works as intended. V6 also materially improves transition DRC with
negligible area cost. The gain is insufficient for robust 250-MHz closure.

## New critical path

```text
u_cpu0/mem_wb_reg/rd_out_reg[4]
  -> forwarding-unit WB register match/select
  -> forwarded ALU input B
  -> unsigned less-than comparator
  -> branch decision / redirect control
  -> instruction_fetch/PC_reg[1]
```

The data arrival is approximately `3.809 ns`; setup plus `0.100 ns`
uncertainty leaves `37.3 ps`. The next timing experiment, if authorized,
should isolate branch comparison from the general ALU operand path or pipeline
branch resolution. The former is lower risk; the latter changes branch
latency and requires a wider architectural regression.

## Functional and power gates

- Whole-SoC Verilator: PASS.
- 250-MHz 1-KiB encrypt/decrypt/tamper: PASS, 1,158 active cycles.
- Consolidated Xcelium: 14/14 groups PASS.
- Dedicated non-zero ATU/DMA regression: 76/76 PASS.
- SRAM/ICG structure: preserved.

The Genus vectorless total of approximately `7.39290 W` is not an accepted
power measurement because placeholder SRAM models dominate it. Joules is
skipped because v6 fails the timing-margin gate; its matching VCD is retained
for later use only if the timing candidate becomes acceptable.
