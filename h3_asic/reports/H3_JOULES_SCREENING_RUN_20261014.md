# H3 Joules activity screening run — 2026-10-14

## Status

**Tool flow proven; result is not claim-ready.** Joules 23.10 successfully
read the preserved Genus baseline database, mapped an Xcelium RTL VCD onto
the gate-level `h3_soc_top` hierarchy, and completed average power analysis.

The trace must not be used as an ECO/PERF or final ASIC power claim because
the testbench terminated on a UART KAT mismatch at 100.125 us.

## Provenance

```text
Genus run:       h3_syn_20261013_202839
Database:        outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db
VCD:             h3_asic/work/xrun_activity/h3_soc_top_activity.vcd
VCD size:        ~11 MB
VCD DUT:         /tb_h3_firmware_kat/dut
Joules design:   /h3_soc_top
Window:          0 ps to 100125000 ps (100.125 us)
Power mode:      average
```

Activity annotation completed with 99.60% sequential-output coverage
(45,895 of 46,075 flops) and 37.16% driver-net coverage. Memory annotation is
low because the activity came from RTL simulation while the power design uses
SRAM macros; this is another reason the number is screening-only.

## Screening result

| Category | Leakage (W) | Internal (W) | Switching (W) | Total (W) |
| --- | ---: | ---: | ---: | ---: |
| Memory | 10.0000 | 0.933301 | 0.000008 | 10.9333 |
| Register | 0.000042 | 0.027859 | 0.000020 | 0.027920 |
| Logic | 0.000026 | 0.000077 | 0.000161 | 0.000264 |
| **Total SoC** | **10.0001** | **0.961237** | **0.000188** | **10.9615** |

Top hierarchy totals include IMEM `3.77337 W`, D-cache0 `2.00244 W`,
D-cache1 `2.00028 W`, DMEM `1.88003 W`, and ASCON `0.489432 W`.

## Known limitations and next gate

- The KAT testbench stopped with `KAT UART mismatch: got=48 expected=41`.
- No matched ECO/PERF idle windows were measured.
- Analysis was pre-layout and average-power, not SPEF/post-route.
- Database was written by Genus 23.10-p004_1 and read by Joules 23.10-p104_1;
  Joules reported a version mismatch warning.

Next gate: produce a PASSing full-SoC packet workload with explicit idle gaps,
generate matched ECO and PERF VCD/SAIF, then rerun Joules and compare energy
per packet at equal throughput.
