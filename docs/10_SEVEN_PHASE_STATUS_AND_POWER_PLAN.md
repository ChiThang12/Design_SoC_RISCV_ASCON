# Seven-Phase Status And Vivado Power Plan

Last updated: 2026-10-13. This plan separates evidence available without a
board from claims that require hardware.

| Phase | Gate | Current status | Next evidence |
| --- | --- | --- | --- |
| 0 | RTL, firmware, and protocol simulation | Closed | Full regression pass, NIST/DMA/UART/WFI tests. |
| 1 | 20 MHz implementation artifact | Historical board closure; current source rebuild open | Rebuild current WFI/DMA source and archive WNS/WHS/DRC/manifest. |
| 2 | 1--16 B secure packet | Historical board closure; current source simulation closed | Re-run board encrypt/decrypt/tamper after Phase 1 rebuild. |
| 3 | 1 KiB/8 KiB DMA transport | Simulation closed | Host commands and board reference verification. |
| 4 | ECO/PERF functional distinction | Simulation closed | Current ECO=WFI and PERF=polling policy must pass 100 board transactions. |
| 5 | Workload-derived FPGA power | Ready to run in Vivado; no local Vivado installation | Post-route SAIF power reports for identical ECO/PERF workloads. |
| 6 | Competition demo and external energy | Open | Board current/logic-analyzer evidence, dashboard, and reproducible package. |

## What Can Be Measured Without A Board

Phase 5 can be completed as an FPGA implementation estimate once Vivado is
available. It requires a timing-clean routed checkpoint and a SAIF generated
from a workload simulation of the same implementation hierarchy. It does not
require a physical PYNQ-Z2.

The ASIC path is maintained separately under `h3_asic/`. It reuses the
canonical RTL but requires technology libraries, LEF/QRC, SDC, PVT setup, and
a Cadence synthesis/physical-design methodology. Its power numbers must be
reported separately from Vivado FPGA estimates.

The command is:

```bash
H3_DCP=/path/to/post_route.dcp \
H3_SAIF=/path/to/eco_idle.saif \
H3_ACTIVITY_SCOPE=h3_pynq_z2_top/u_soc \
vivado -mode batch -source h3_fpga/scripts/report_power_from_saif.tcl
```

Repeat with a PERF-polling SAIF from the same packet schedule. Archive both
`power_saif_impl.rpt` files and their `POWER_SAIF_PROVENANCE.txt` files.

## Interpretation

Use only matched runs: same checkpoint, clock, temperature/voltage assumptions,
payload, number of packets, and observation window. Report:

```text
dynamic_reduction = (P_dynamic_perf - P_dynamic_eco) / P_dynamic_perf
energy_estimate   = P_total_estimate * workload_duration
```

The result is an FPGA tool estimate. It is not board-input power, ASIC power
gating, DVFS, or energy per packet measured at the supply.

Phase 5 means baseline measurement, RTL/enable optimization, rebuild and
timing check, then a second measurement using the same workload. Comparing
different bitstreams or different traffic patterns is not valid evidence.

## Optimization Already Applied

The firmware now makes the runtime policy physically meaningful to the CPU
datapath: ECO executes `WFI` only while RX is empty; PERF polls UART status.
The secure protocol, clock, and bitstream source stay the same. The UART
packet regression asserts both policy states, so this optimization is backed
by end-to-end simulation rather than counters alone.

There is currently no explicit clock gating in the CPU, ASCON, DMA, or SoC.
The design uses WFI and sequential enable/hold behavior while the FPGA root
clock remains present. This supports an activity-reduction claim only.
