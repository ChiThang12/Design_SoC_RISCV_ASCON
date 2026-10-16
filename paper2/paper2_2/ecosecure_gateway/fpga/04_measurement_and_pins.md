# 04 - Measurement And Pin Plan

## Measurement Policy

The demo must separate four kinds of numbers:

| Metric | Source | Meaning |
| --- | --- | --- |
| Firmware cycles | RISC-V cycle counter or SoC counter | board internal operation timing |
| Busy pulse | PMOD pin measured by MCU/logic analyzer | independent hardware timing |
| End-to-end UART latency | host or MCU frame timestamps | real demo latency including serial protocol |
| Sustained DMA/core throughput | RTL benchmark or board benchmark mode | accelerator datapath capacity |

Do not report UART-limited throughput as ASCON hardware throughput. UART at
921600 baud is roughly 92 KiB/s before framing overhead and will hide the ASCON
datapath capability.

## PMOD Debug Outputs

Target PMOD/debug signals:

| Signal | Direction | Purpose |
| --- | --- | --- |
| `busy` | FPGA to MCU/logic analyzer | pulse while ASCON operation is active |
| `done` | FPGA to MCU/logic analyzer | pulse when operation completes |
| `tag_fail` | FPGA to MCU/LED | tamper/fail-closed evidence |
| `context_id[0]` | FPGA to MCU/logic analyzer | selected active context for 2-context demo |

Implementation rule:

- register each output before the pad
- avoid combinational glitches
- keep output active long enough for logic analyzer/MCU capture, or emit a
  one-cycle pulse only if the MCU timer capture path is verified

## Initial Pin Usage

The exact PYNQ-Z2 PACKAGE_PIN values must be filled from the board master XDC.

Suggested logical assignment:

| Board function | Logical signal |
| --- | --- |
| PMOD UART RX into FPGA | `uart_rx` |
| PMOD UART TX from FPGA | `uart_tx` |
| PMOD debug 0 | `busy` |
| PMOD debug 1 | `done` |
| PMOD debug 2 | `tag_fail` |
| PMOD debug 3 | `context_id[0]` |
| LED 0 | heartbeat or boot done |
| LED 1 | ASCON busy |
| LED 2 | ASCON done |
| LED 3 | tag fail |

## Board Benchmark Plan

Use three benchmark modes:

1. **KAT mode:** one fixed short vector; proves correctness.
2. **Packet mode:** 1 KiB and 8 KiB payloads over UART; proves host exchange.
3. **On-board bench mode:** firmware repeats N operations over DMEM buffers;
   reports cycles without UART payload transfer in the timed region.

For the competition report, keep a table like:

| Payload | Firmware cycles | Busy pulse ns | UART e2e ms | Host verify |
| ---: | ---: | ---: | ---: | --- |
| 1 KiB | TBD | TBD | TBD | PASS |
| 8 KiB | TBD | TBD | TBD | PASS |

## MCU Phase

MCU is not required for the first board bring-up. Add it after:

1. board prints `HELLO`
2. board prints `ASCON_KAT PASS`
3. host sends payload and verifies `PASS`

When MCU is added, it should emit JSON lines:

```json
{"seq":123,"busy_ns":4120,"e2e_us":9800}
```

The dashboard joins MCU data with FPGA/host data by `seq`.
