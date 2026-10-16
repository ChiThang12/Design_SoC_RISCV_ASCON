# EcoSecure Gateway FPGA Demo Plan - PYNQ-Z2

The internal RTL codename `H3` remains in source identifiers and Vivado file
names; the board demonstration is presented as EcoSecure Gateway.

This folder is the planning and task-control area for the EcoSecure Gateway
FPGA competition demo.

The selected FPGA target is **PYNQ-Z2 / Zynq-7020**. The selected RTL source is
the reduced H3 tree:

```text
paper2/paper2_2/ecosecure_gateway/src/soc_top.v
```

The demo intentionally focuses on the clear research path:

- RISC-V CPU control plane
- ASCON multi-context accelerator
- ASCON DMA path
- dual-core/coherency evidence where needed for the paper claim
- UART host control for board demonstration

The larger root-level SoC remains useful as a reference, but it is not the
primary FPGA demo target for this package. This avoids distracting the
competition story with peripherals that are not needed for the H3 claim.

## Final Demo Direction

The final demo is built in four phases:

| Phase | Goal | Board-visible result |
| ---: | --- | --- |
| 1 | Boot and UART bring-up | Board prints `HELLO` / `PASS` |
| 2 | Fixed ASCON KAT | Board prints ASCON KAT `PASS` |
| 3 | Host payload exchange | Host sends payload, FPGA returns ciphertext/tag, host verifies `PASS` |
| 4 | Dashboard and independent measurement | Dashboard + logs + optional MCU/logic-analyzer timing |

The final competition claim should report separate measurements:

- hardware cycles from firmware counters
- ASCON busy pulse timing from PMOD/MCU or logic analyzer
- end-to-end UART/application latency
- sustained DMA/core simulation throughput

Do not merge these into one number.

## Files

| File | Purpose |
| --- | --- |
| `00_current_direction.md` | Current decisions and scope boundaries |
| `01_phase_roadmap.md` | Four-phase implementation roadmap |
| `02_task_backlog.md` | Separate actionable tasks with acceptance criteria |
| `03_boot_and_app_protocol.md` | Bootloader and application protocol target |
| `04_measurement_and_pins.md` | PMOD/LED measurement plan and benchmark policy |

## Current Status

As of this planning snapshot, the RTL simulation evidence is stronger than the
FPGA evidence. The next milestone is not the full dashboard. The next milestone
is:

```text
PYNQ-Z2 bitstream + H3 SoC + UART prints HELLO/PASS
```

After that, add one fixed ASCON KAT, then host payload exchange.
