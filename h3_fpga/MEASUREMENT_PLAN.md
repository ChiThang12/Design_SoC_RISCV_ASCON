# H3 Phase 3 Measurement Plan

Use one bitstream and one firmware image. Change only the UART `POWER_MODE`
command between ECO and PERF.

## Workloads

| ID | Mode | Traffic | Record |
| --- | --- | --- | --- |
| I0 | ECO | idle for 60 s | idle and wake counters |
| T1 | ECO | one 16-byte encrypted packet per second | end-to-end latency and duty cycle |
| T2 | PERF | same packet schedule | comparison baseline |
| S1 | ECO/PERF | alternating streams 0 and 2 | context ID and correctness |
| F1 | ECO/PERF | tampered decrypt | `TAG_FAIL`, no plaintext |

The current board firmware packet path is 1--16 bytes. Report DMA 1 KiB and
8 KiB only after Phase 2B firmware-to-DMA verification passes.

## Collection

1. Send `--power-mode eco` or `--power-mode perf` through `gateway_client.py`.
2. Clear counters with `gateway_client.py --clear-metrics`.
3. Send the workload frames, then use `gateway_client.py --metrics`.
4. Capture PMOD `busy`, `done`, `tag_fail`, and `context_id` with a logic
   analyzer. Compute busy duty cycle over the same window.
5. In Vivado, save `report_timing_summary`, `report_utilization`, and
   `report_power`. Use workload-derived SAIF/VCD for a switching power claim;
   label vectorless power as an estimate.

For a no-board FPGA estimate, use the routed `post_route.dcp` with a
workload-derived SAIF and run
`h3_fpga/scripts/report_power_from_saif.tcl`. Archive the resulting
`power_saif_impl.rpt` with `POWER_SAIF_PROVENANCE.txt`; it is not a board
current measurement.

For the WFI board gate, use `gateway_client.py --repeat 100
--inter-request-ms 100` after clearing counters. Archive its complete log and
the subsequent metrics response. The ECO run must report nonzero idle cycles
and every transaction must verify against the local ASCON reference.

## Required Table Columns

`bitstream SHA256`, clock MHz, mode, workload, packet count, payload bytes,
active cycles, idle cycles, ASCON busy cycles, wake count, busy duty cycle,
UART round-trip latency, correctness result, WNS, estimated/measured power.

Do not call UART round-trip rate ASCON throughput. Do not present FPGA activity
reduction as ASIC power gating, DVFS, retention, or multi-Vt evidence.
