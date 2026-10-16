# H3 Joules KAT-passing baseline — 2026-10-14

## Result

The full-SoC firmware KAT completed successfully in Xcelium and its VCD was
processed by Joules against the macro-mapped baseline database.

```text
Xcelium top:        tb_h3_firmware_kat
Result:              [PASS] CPU firmware triggered ASCON NIST KAT
Simulation finish:   1.552125 ms
VCD DUT mapping:     /tb_h3_firmware_kat/dut -> /h3_soc_top
Joules mode:         average, one frame
```

| Category | Leakage (W) | Internal (W) | Switching (W) | Total (W) |
| --- | ---: | ---: | ---: | ---: |
| Memory | 10.000000 | 0.933333 | 0.000008 | 10.9333 |
| Register | 0.000042 | 0.027820 | 0.000015 | 0.027877 |
| Logic | 0.000026 | 0.000028 | 0.000077 | 0.000130 |
| **SoC subtotal** | **10.0001** | **0.961181** | **0.000099** | **10.9613** |

## Interpretation

- This replaces the earlier failed-UART trace as the functional Joules
  baseline.
- Memory is 99.74% of total power, dominated by macro leakage. RTL switching
  changes can reduce internal/switching energy but will not materially reduce
  this total without a macro sleep/retention or PVT/voltage strategy.
- The trace is a single KAT frame, with no paired idle schedule. It cannot
  demonstrate ECO energy reduction, energy/packet, or Gbps/W improvement.
- Joules reads a Genus `23.10-p004_1` database with Joules `23.10-p104_1`;
  retain this version-mismatch warning in all comparisons.

## Artifacts on server

```text
h3_asic/work/xrun_activity/h3_soc_top_activity.vcd
h3_asic/work/xrun_activity/xrun_rtl_activity.log
h3_asic/work/runs/h3_syn_20261013_202839/joules/h3_soc_top_activity.vcd/
  power_h3_activity.rpt
  power_h3_hierarchical.rpt
  activity_mapping.rpt
```

Next: use a passing packet workload to generate matched PERF and ECO VCDs,
then calculate energy/packet with equal payload and equal secure output.
