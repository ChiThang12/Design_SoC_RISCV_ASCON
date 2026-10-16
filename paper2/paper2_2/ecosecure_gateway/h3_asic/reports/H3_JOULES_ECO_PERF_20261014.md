# H3 Joules ECO/PERF Matched-Packet Screening — 2026-10-14

## Decision

Both runs completed and the secure packet test passed, but this comparison is
**inconclusive for a low-power claim**. ECO is only `12.5 uW` below PERF in
average total power (`0.000114%`), while modeled SRAM leakage is about `10 W`.
The traces also finish `320 ns` apart. Retain this as a reproducible baseline;
do not present it as an accepted ECO saving.

## Common experiment contract

| Item | Value |
| --- | --- |
| Synthesized design | `h3_syn_20261013_202839`, macro-mapped `h3_soc_top` DB |
| Power tool | Joules 23.10; database was produced by Genus 23.10-p004_1 (Joules reports a patch-version mismatch) |
| Analysis | Pre-layout, average power, VCD activity, no SPEF; screening only |
| Testbench | `tb_h3_firmware_uart_packet` with `H3_POWER_DUMP` and `H3_POWER_PROFILE_ONLY` |
| Functional work | Same reset/boot, production framed `POWER_MODE`, one checked 16-byte NIST direct-AEAD packet, same 1000-cycle pre/post quiet intervals |
| DUT VCD scope | `/tb_h3_firmware_uart_packet/dut` mapped to Joules `/h3_soc_top` |
| ECO behavior | `POWER_MODE=ECO`, WFI during controlled idle |
| PERF behavior | `POWER_MODE=PERF`, polling during controlled idle |

Both Xcelium simulations ended with their matched-profile PASS message:

| Profile | VCD | Simulation finish |
| --- | --- | --- |
| ECO | `h3_asic/work/xrun_activity/h3_power_eco.vcd` | `505.895 us` |
| PERF | `h3_asic/work/xrun_activity/h3_power_perf.vcd` | `506.215 us` |

## Joules average-power result

All units are W unless stated otherwise. Values below are reconstructed from
the Joules category totals; report printout rounds the grand total to
`10.9619 W` in both cases.

| Metric | ECO | PERF | ECO − PERF |
| --- | ---: | ---: | ---: |
| Leakage | 10.000068 | 10.000068 | ~0 |
| Internal | 0.961452 | 0.961458 | -6.016 uW |
| Switching | 0.000388068 | 0.000394568 | -6.500 uW |
| Total | 10.961908 | 10.961921 | -12.516 uW (`-0.000114%`) |
| Memory total | 10.933327 | 10.933327 | 0 |
| Register total | 0.0280241 | 0.0280280 | -3.9 uW |
| Logic total | 0.000549631 | 0.000558216 | -8.585 uW |

The slight ECO reduction is directionally correct, but not decision-grade:

- SRAM is `99.74%` of reported total and contributes the fixed `10 W` leakage
  floor in both cases.
- The power-sensitive component (internal + switching) changes by only about
  `12.5 uW` out of `961.8 mW`.
- The VCD observation windows are not exactly identical (`320 ns` difference),
  so an energy-per-packet number from these full boot-to-finish traces would be
  biased.

## Artifacts

Remote project root is `/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705`.

```text
h3_asic/work/xrun_activity/xrun_power_eco.log
h3_asic/work/xrun_activity/xrun_power_perf.log
h3_asic/work/runs/h3_syn_20261013_202839/joules/h3_power_eco.vcd/power_h3_activity.rpt
h3_asic/work/runs/h3_syn_20261013_202839/joules/h3_power_eco.vcd/power_h3_hierarchical.rpt
h3_asic/work/runs/h3_syn_20261013_202839/joules/h3_power_perf.vcd/power_h3_activity.rpt
h3_asic/work/runs/h3_syn_20261013_202839/joules/h3_power_perf.vcd/power_h3_hierarchical.rpt
```

## Required next measurement

The fixed-window rerun is complete. The testbench begins VCD activity after
the `POWER_MODE` response is acknowledged and applies
`POWER_WINDOW_CYCLES = 50000` to both profiles. Both Xcelium runs pass; the
new VCDs and separate Joules output directories use the `fixed50k` tag.

### Accepted fixed-window result

| Metric | ECO fixed50k | PERF fixed50k | ECO − PERF |
| --- | ---: | ---: | ---: |
| Leakage | 10.0000678 W | 10.0000678 W | ~0 |
| Internal | 0.746069 W | 0.745925 W | +143.688 uW |
| Switching | 0.235456 mW | 0.277873 mW | -42.418 uW |
| Total | 10.746372 W | 10.746271 W | **+101.273 uW (+0.000942%)** |

This is a valid negative result for the current profile implementation: ECO
does reduce switching slightly, but its internal-power increase is larger, so
it does not reduce total or dynamic power in this controlled window. Do not
accept POWER_MODE/WFI alone as an RTL low-power candidate. SRAM leakage stays
at `10.000068 W` (`93.06%` of total), so only a much larger dynamic reduction
or a true memory/voltage architecture change can materially move total power.

### Energy normalization for the fixed window

The profile testbench runs at 100 MHz (`10 ns` period), hence `50,000` cycles
is exactly `500 us`. There is one checked secure packet in each captured
window, so the following is **energy per measured one-packet window** (not a
post-route or sustained-throughput energy claim):

| Metric | ECO fixed50k | PERF fixed50k | ECO − PERF |
| --- | ---: | ---: | ---: |
| Total energy/window | 5.373186 mJ | 5.373136 mJ | +0.050636 uJ |
| Dynamic energy/window (internal + switching) | 373.152311 uJ | 373.101676 uJ | +0.050635 uJ |

The near-identical result confirms that the present WFI/poll policy is not a
material low-power optimization under the tested packet-plus-idle workload.

The next actionable Phase-4 experiment is one safe datapath/control RTL
candidate (DMA/FIFO register enable or ASCON idle operand isolation), validated
by regression -> macro Genus timing/DRC -> this same fixed-window Joules flow.
Keep this pre-layout Genus/Joules result separate from the future routed
Innovus/SPEF/Voltus result.
