# H3 250-MHz DMA configuration-snapshot v4 result

Date: 2026-10-16 ICT  
Genus run: `h3_250mhz_dma_cfg_snapshot_v4_20261016_082944`  
Decision: **REJECT for 250-MHz PD; retain as a characterized RTL step**

## Synthesis result

The run completed normally with no unresolved or empty modules. The mapped
design retains the expected 72 SRAM macros and 32 explicit `TLATNCAX2`
SRAM-port ICG cells. Global inferred clock gating remained disabled.

| Metric | v3 JALR fast path | v4 DMA snapshot | Decision |
| --- | ---: | ---: | --- |
| Setup WNS at 4.000 ns | +13.7 ps | **+3.2 ps** | Fails +300-ps pre-layout margin |
| TNS / violating paths | 0 / 0 | 0 / 0 | Nominal pass only |
| Leaf instances | 92,114 | 92,126 | +12 |
| Sequential instances | 28,733 | 28,802 | +69 |
| Total estimated area | 38,733,404.864 | 38,733,682.779 | +0.00072% |
| Max-transition violation total | 229 | **364** | Regression |
| Max-capacitance violation total | 552 | 552 | Unchanged |
| Max-fanout violation total | 175 | 177 | Slight regression |

V4 removes the previous context-selected DMA geometry feedback from the worst
path. The new worst path is in CPU0: EX/MEM destination forwarding, unsigned
branch comparison, branch/hazard flush generation, multiplier dispatch and
the multiplier E1 operand register. Arrival is about 3.848 ns; setup plus
100-ps clock uncertainty leaves only about 3 ps.

## Matched Joules result

Joules 23.10-p104_1 used the v4 Genus database and the passing 250-MHz active
DMA VCD. The window is 1,158 cycles / 4.636 us for the same 1-KiB secure
transaction. Xcelium reports encrypt/decrypt/tamper PASS.

| Metric | 250-MHz v1 | 250-MHz v2 | 250-MHz v4 |
| --- | ---: | ---: | ---: |
| Internal power | 83.2301 mW | 83.2457 mW | **83.3693 mW** |
| Switching power | 3.75942 mW | 3.76468 mW | **3.76026 mW** |
| Dynamic power | 86.98952 mW | 87.01038 mW | **87.12956 mW** |
| Dynamic energy / transaction | 0.403283 uJ | 0.403380 uJ | **0.403933 uJ** |
| Throughput | 1.76857 Gbit/s | 1.76857 Gbit/s | **1.76857 Gbit/s** |

V4 dynamic energy is about 0.161% above v1 and 0.137% above v2. The added DMA
snapshot state therefore fixes attribution of the old DMA timing path but is
not a power improvement. The reported 7.20004-W leakage remains the known SRAM
Liberty placeholder and is not a silicon claim.

## Next controlled candidate

Candidate v5 removes the false ID/EX-flush feedback from multiplier dispatch
and holds multiplier E1 operands when no MUL is issued. This directly targets
the v4 critical endpoint while also exposing a clean register enable and
avoiding unnecessary operand transitions. It does not enable global inferred
ICG, alter the SRAM topology, or change the 250-MHz constraint.

Pre-synthesis verification is complete:

- Verilator full-SoC elaboration/lint: PASS;
- Xcelium firmware NIST KAT: PASS;
- Xcelium 1-KiB DMA encrypt/decrypt/tamper: PASS;
- active transaction remains exactly 1,158 cycles.

The user-run synthesis command is:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
source ~/.tool_setup.csh
genus -f h3_asic/scripts/run_genus_250mhz_mul_enable_v5.tcl
```

Accept v5 for 250-MHz physical feedback only if WNS is at least +0.3 ns, TNS
is zero, DRC counts do not regress, function/cycles remain unchanged, and
matched Joules does not increase dynamic energy. Global inferred ICG remains a
separate candidate after a timing-robust RTL base exists.
