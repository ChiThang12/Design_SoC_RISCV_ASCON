# ASIC Power Report

## Run identity

| Field | Value |
| --- | --- |
| RTL revision | TODO: git commit/hash |
| Tool/version | TODO |
| Top | `h3_soc_top` |
| Library/corner | TODO |
| Voltage/temperature | TODO |
| Clock | TODO |
| Netlist stage | RTL / synthesized / post-route |
| Activity | ECO/PERF, SAIF/VCD path and scope |

## Results

| Workload | Dynamic power | Leakage | Total power | Energy/packet | Timing slack |
| --- | ---: | ---: | ---: | ---: | ---: |
| ECO | TODO | TODO | TODO | TODO | TODO |
| PERF | TODO | TODO | TODO | TODO | TODO |

## Claim rules

Only compare ECO and PERF with the same clock, voltage, PVT, netlist stage,
payload schedule, packet count, and observation window. State whether results
are pre-layout or post-layout. Do not use FPGA Watt values in this table.
