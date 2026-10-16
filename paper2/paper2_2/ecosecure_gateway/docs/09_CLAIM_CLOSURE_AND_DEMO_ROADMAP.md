# Claim Closure And Demo Roadmap

This document turns the remaining competition claims into explicit acceptance
gates. A claim is allowed only after its gate, evidence, and report are closed.
The accepted 20 MHz PYNQ-Z2 artifact remains the functional-demo baseline.

## Current Baseline

The following is proven on PYNQ-Z2 at 20 MHz:

- Boot KAT, repeated UART requests, and CRC-framed transport.
- Two ASCON contexts: encrypt and decrypt on contexts 0 and 1.
- Fail-closed decrypt: a modified tag returns `TAG_FAIL` and zero data.
- ECO/PERF command framing and power-counter reads.

It is not yet valid evidence for 100 MHz performance, 1/8 KiB host DMA,
3 Gbps board throughput, or measured energy reduction.

## Claim Gates

| Claim | Required implementation | Board acceptance | Evidence to archive | Forbidden shortcut |
| --- | --- | --- | --- | --- |
| 100 MHz FPGA operation | Close the existing cache/DMA timing and reset warnings without reducing the target clock. | Program the 100 MHz bitstream; repeat boot, context encrypt/decrypt, and tamper tests. | Bitstream SHA-256, XDC, timing/utilization/DRC reports, COM log. | A positive 20 MHz WNS does not prove 100 MHz. |
| 1 KiB/8 KiB DMA end-to-end | Close long-frame parser, DMEM linker allocation, UART CRC, and response integrity. | Host transmits, receives, and reference-verifies 1 KiB and 8 KiB encrypt/decrypt vectors. | Regression log, host log, payload hashes, DMA cycles, UART elapsed time. | UART elapsed time is not ASCON/DMA throughput. |
| Near-3 Gbps accelerator throughput | Timing-clean 100 MHz DMA/core data path and a defined cycle counter window from DMA start to final write completion. | Run 1 KiB and 8 KiB vectors on the 100 MHz board image; compare output to reference. | Cycle count, formula, payload length, clock, DMA mode, context, 5-run median. | Do not divide UART bytes by time and call it accelerator throughput. |
| ECO energy reduction | Lossless FIFO-level WFI wake is implemented; now define a repeatable matched workload and measure it. | `idle_cycles > 0` in ECO; same packet sequence succeeds in ECO/PERF; current/power measurement repeats consistently. | Firmware hash, counter log, SAIF/VCD power report, meter CSV, test conditions. | `POWER_MODE` register writes or vectorless power alone are not energy proof. |
| Smart-city demo | ESP32 payload/nonce policy, response flow control, laptop read-only receiver/dashboard. | Normal traffic, two contexts, and tamper event shown live. | Wiring diagram, ESP32 source, dashboard source, video/script, captured logs. | Do not connect ESP32 TX and USB-UART TX together on W13. |

## Workstream A: Preserve The Functional Demo

Freeze the accepted 20 MHz image as `functional_20mhz`. Use it for all
external-device and dashboard work until a replacement passes the same board
regression.

Acceptance sequence after every firmware/RTL change:

1. `HELLO KAT PASS` after SW0 reset/run.
2. Encrypt on streams 0, 1, and 3.
3. Valid decrypt on streams 0 and 3.
4. Tampered decrypt on streams 0 and 3, requiring `TAG_FAIL` and no data.
5. Save the COM log beside the bitstream report.

## Workstream B: Restore ECO/WFI Safely

### Root Cause To Avoid

The old implementation used an edge-only FIFO-empty-to-nonempty interrupt to
wake `WFI`. Firmware could acknowledge that edge and execute `WFI` before it
consumed queued FIFO bytes. No later edge existed, so the CPU slept while a
request remained in RX FIFO.

### Required Architecture

Implemented in the current RTL/firmware source: a dedicated **wake-only
level** from `uart_rx_pending =
!rx_fifo_empty` into the CPU WFI logic. It must wake or prevent WFI while the
RX FIFO is non-empty, but must not enter the external-interrupt trap path.
The existing UART interrupt can remain a separate observability/control
mechanism.

Simulation evidence now closed:

1. `uart_rx_pending` is exported from `uart_top` through `h3_soc_top`.
2. `wfi_wake_event` participates in WFI entry/wake only,
   not interrupt dispatch.
3. The firmware drains received bytes and executes `WFI` only when
   the FIFO is empty. Do not acknowledge a wake edge as the condition for
   receiving a frame.
4. A directed CPU test proves a level wake resumes normal execution without
   an interrupt trap; the packet test proves firmware enters WFI, wakes on
   UART receive, then completes encrypt/decrypt/tamper traffic.

Remaining board work:

1. Rebuild/program the 20 MHz image containing this source.
2. Run board-rate immediate stream 0 -> stream 1 replay, a burst of packets,
   and an idle gap before each packet.
3. Keep WFI enabled on the accepted board image only after that gate passes.

Pass criterion: the board reports nonzero `idle_cycles`, repeated packets
remain correct, and no timeout occurs across at least 100 host transactions.

## Workstream C: ECO/PERF Power Evidence

Use the same bitstream, same clock, same payload, and same test duration for
every row. Report median and range across at least five runs.

| Workload | Required fields |
| --- | --- |
| Idle for 60 s | ECO/PERF mode, active/idle/wake counters, average board input power. |
| 1 packet/s for 60 s | Packet count, wake latency, active/idle ratio, energy per packet. |
| 64 B equivalent packet stream | Packet rate, UART latency, ASCON busy duty cycle. |
| 1 KiB / 8 KiB DMA | Only after Workstream E closes; report DMA cycles separately from UART time. |

Measurement hierarchy:

1. Firmware counters plus PMOD `busy`/`done` timing establish activity.
2. Workload-derived SAIF/VCD drives Vivado `report_power`; label it an FPGA
   estimate.
3. An INA219, USB power meter, or bench supply at the board input measures
   total board trend. Record voltage, sample interval, meter model, cable,
   peripherals, and baseline. It is not isolated PL power.

Only claim an energy reduction when the same workload produces a repeatable
ECO-versus-PERF difference in both activity counters and external measurement.

The current RTL has no explicit clock-gating cell or gated clock in the CPU,
ASCON, DMA, or SoC. WFI holds the CPU pipeline state and the ECO policy
reduces switching activity; the root FPGA clock still reaches the design and
peripherals. Any stronger clock-gating claim requires a separate RTL change,
timing/regression proof, and new power evidence.

Phase 5 is an iterative measurement loop: measure a baseline, implement one
optimization, rerun functional and timing gates, regenerate SAIF for the same
workload, and keep the change only if the matched power report improves.

## Workstream D: 100 MHz Performance Closure

This is a separate performance artifact, not a prerequisite for the 20 MHz
demo. Start only after the functional demo is frozen.

1. Use the current negative-WNS 100 MHz reports to identify the single worst
   endpoint and remove one root cause at a time: cache/DMA critical paths,
   routing congestion, then asynchronous-reset controls into BRAM address
   cones.
2. Run directed regressions after each RTL change, including direct packet,
   DMA, context latch, and fail-closed decrypt tests.
3. Build the 100 MHz image. Require post-route WNS >= 0.5 ns, WHS >= 0 ns,
   zero DRC errors, and no unresolved reset-to-BRAM functional risk.
4. Program PYNQ-Z2 and repeat the full Workstream-A acceptance sequence.
5. Do not use 100 MHz throughput tables until step 4 passes.

## Workstream E: 1 KiB/8 KiB DMA Board Closure

Firmware-to-UART/DMA simulation is closed for both 1 KiB and 8 KiB, including
valid decrypt and fail-closed tamper behavior. The remaining gate is a newly
implemented and board-tested artifact, not a simulation workaround.

1. Rebuild a timing-clean board artifact with the 8 KiB authenticated-decrypt
   staging RAM, then pass implementation and timing checks.
2. Add host retry/timeout behavior and a final ASCON-reference verification.
3. Pass board-rate loopback tests for 1 KiB and 8 KiB before invoking DMA.
4. Timestamp separately: host transport time, firmware setup cycles,
   `DMA_START -> DMA_DONE` cycles, and response transport time.
5. Run encrypt, valid decrypt, and tampered decrypt for each length. A DMA
   authentication failure must return no plaintext.

The only valid near-3 Gbps number is the measured DMA/core interval at a
timing-clean 100 MHz clock. The 115200-baud UART link is a demonstration
transport and must be displayed separately.

## Workstream F: ESP32 And Dashboard Demo

### Wiring

| Source | Destination | Purpose |
| --- | --- | --- |
| ESP32 TX | PYNQ-Z2 W13 / PMOD JB pin 10 | Sensor request input. |
| PYNQ-Z2 W18 / PMOD JA pin 9 | USB-UART RX and optional ESP32 RX | Ciphertext/tag response and acknowledgment. |
| ESP32 GND, USB-UART GND | PYNQ-Z2 GND | Common logic reference. |

Leave USB-UART TX disconnected from W13 while ESP32 is the live producer.
Use a mux or a separate FPGA RX only if the laptop must also inject frames
during the same demo.

### Sensor Record And Security Policy

Fix a 16-byte record before writing the ESP32 firmware, for example:

`context | sensor_type | sequence[2] | timestamp[4] | value_a[2] |
value_b[2] | alarm | reserved[3]`

Maintain a unique, monotonically increasing 128-bit nonce per context on the
ESP32. The laptop records the nonce/sequence and flags duplicates. The current
board firmware accepts caller-provided nonces; replay rejection is therefore a
demo-layer/next-firmware requirement, not a claim already proven by ASCON.

### Dashboard Views

Build only after the ESP32 transport is stable:

1. Normal telemetry: decoded sensor values, context, nonce/sequence, and
   verified ciphertext/tag status.
2. Context view: stream/context 0 vs 1 counters and PMOD context transition.
3. Security view: tamper injection, `TAG_FAIL`, zero plaintext, and alert log.
4. Evidence view: packet latency, busy duty cycle, and clearly labelled
   ECO/PERF results once Workstream C is closed.

The laptop dashboard should be a serial listener in ESP32-demo mode; it must
not transmit onto W13.

## Execution Order

1. Freeze and document the current functional 20 MHz board demo.
2. Implement Workstream B and close WFI correctness at 20 MHz.
3. Execute Workstream C to obtain the first valid ECO/PERF evidence.
4. In parallel, implement ESP32 framing, nonce policy, and dashboard from
   Workstream F using the frozen 20 MHz image.
5. Close Workstream D for a separate 100 MHz performance artifact.
6. Close Workstream E only after the 100 MHz image and long-frame transport
   are stable.

This ordering protects the competition demo from the high-risk DMA/timing
work while still creating a rigorous path to every performance and low-power
claim.
