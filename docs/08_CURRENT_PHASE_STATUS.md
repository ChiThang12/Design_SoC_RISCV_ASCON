# EcoSecure Gateway Current Phase Status

Internal codename: `H3`. This is the current delivery and claim boundary for
the EcoSecure Gateway competition build.

Last updated: 2026-10-25

This file is the current claim boundary for the H3 competition build. It
separates simulation evidence from evidence that still requires the PYNQ-Z2.
The canonical demo is `h3_core/rtl/h3_soc_top.v`: one RISC-V CPU, two physical
ASCON contexts, UART register-direct secure packets, and ECO/PERF activity
control. Dual-core/MESI is archived research, not a board-demo gate.

## Summary

| Phase | Status | Claim allowed now |
| --- | --- | --- |
| Phase 0: RTL closure | CLOSED | RTL/firmware simulation claims listed below. |
| Phase 1: PYNQ bring-up | Historical board closure at 20 MHz; current FPGA-safe rebuild closed offline | The new 20 MHz artifact has WNS +25.534 ns, WHS +0.039 ns and zero REQP-1839/1840 violations; it still requires the final selected-frequency board gate. |
| Phase 2: 1--16 B secure packet | BOARD CLOSED | Encrypt/decrypt, two contexts, CRC, and fail-closed tamper behavior pass on PYNQ-Z2. |
| Phase 2B: 1/8 KiB firmware DMA | CLOSED IN SIMULATION; BOARD OPEN | Firmware-to-UART/DMA round trips are simulated; no board DMA or throughput claim. |
| Phase 3: ECO/PERF evidence | WFI CLOSED IN SIMULATION; BOARD/ENERGY OPEN | Lossless UART FIFO-level wake passes simulation; no rebuilt board image or energy measurement yet. |
| Phase 4: competition package | STARTED | Bitstream, XDC, firmware, host verifier, and board report exist; ESP32/dashboard/measurement package remains open. |

## Phase 0: RTL Closure And Simulation - CLOSED

The latest `bash h3_core/scripts/run_phase0_regression.sh` passed.

Verified evidence:

- Firmware BRAM image is word aligned; boot emits `HELLO KAT PASS`.
- CPU JAL/JALR call-return, fetch-stall, and level-triggered WFI-resume tests
  pass.
- UART packet firmware verifies both ASCON contexts, encrypt, tampered
  decrypt fail-closed behavior, CRC rejection, power-mode, and metrics.
- ASCON NIST boundary regression: 74 pass, 0 fail.
- ASCON DMA RTL regression: 76 pass, 0 fail.
- DMA pipeline stress passes from 128 B through 8 KiB. Simulated 100 MHz
  results are 2.844 Gbps at 1 KiB and 2.990 Gbps at 8 KiB.
- UART peripheral regression: 60 pass, 0 fail.

These are simulation results only. The DMA throughput numbers are not UART
throughput and are not measurements from a PYNQ-Z2 board.

## Phase 1: PYNQ-Z2 Timing And Electrical Bring-Up - FUNCTIONAL BOARD CLOSED AT 20 MHz

The accepted board artifact is
`h3_fpga/reports/fpga_bringup_20261012_20mhz_uartpoll_14jobs/`.
It has a post-route WNS of `+6.150 ns`, WHS of `+0.014 ns`, zero DRC errors,
and was programmed successfully on PYNQ-Z2. The board prints `HELLO KAT PASS`
and accepts repeated UART transactions over COM6.

Board-proven signals and paths are USB-UART RX/TX, SW0 reset/run control,
ASCON completion, context selection, and `tag_fail`. The functional bitstream
runs at 20 MHz and is the only accepted live-demo image at this time.

The current FPGA-safe offline artifact is
`h3_fpga/reports/phase0_fpga_safe_r3_20mhz_20261025/`. It has routed
`WNS=+25.534 ns`, `WHS=+0.039 ns`, zero DRC errors, and zero
`REQP-1839`/`REQP-1840` violations. It is not yet a new board claim because it
has not been programmed. The remaining Vivado warnings are `IOSR-1` IOB
packing and the expected PL-only `ZPS7-1`; neither is suppressed. The
frequency sweep and 200 MHz evidence ledger are in
`11_FPGA_200MHZ_CLOSURE.md`.

## Phase 2: Secure Packet Firmware - BOARD CLOSED

The stable board protocol is the direct ASCON path for 1--16 byte sensor
records. It supports two security contexts and a framed UART request/response
with CRC16.

Verified behavior:

- Normal encrypt returns ciphertext and tag.
- Stream mapping selects context 0 or 1.
- Tampered decrypt returns `TAG_FAIL` and zero payload; candidate plaintext is
  not returned.
- `POWER_MODE`, metrics, and counter-clear commands are covered in simulation
  and return valid framed responses on PYNQ-Z2.

PYNQ-Z2 evidence: streams 0/1 (context 0) and stream 3 (context 1) encrypt
and verify against the local ASCON reference. Valid decrypt recovers the
expected plaintext on contexts 0 and 1. A one-bit tag modification returns
`TAG_FAIL` with zero data on both contexts. See the 20 MHz run report.

## Phase 2B: Firmware DMA For 1 KiB And 8 KiB - CLOSED IN SIMULATION

`tb_h3_firmware_dma_packet.v` now verifies framed UART ingress, DMEM staging,
ASCON DMA, response serialization, valid decrypt, and fail-closed tampered
decrypt. It checks FIFO and physical-UART bytes plus response CRCs.

Verified evidence:

- 1 KiB: Icarus run passes encrypt, valid decrypt, and tampered decrypt at
  `23.547 ms` simulation time.
- 8 KiB: the same timing testbench passes on Verilator at `184 ms` simulation
  time. It is parameterized with correctly sized capture arrays and a
  payload-scaled UART watchdog.
- DMA data crossing is canonical byte order in both directions; firmware
  begins DMA requests with an explicit controller reset boundary; D-cache
  snoop/invalidate control is enabled for the staged buffers.
- Authenticated decrypt staging is 1024 64-bit beats, enough for 8 KiB, and
  the FIFO release handshake retires a beat only after FIFO acceptance.

This does not prove a PYNQ-Z2 long-frame result, UART transport rate, DMA
cycle count, or accelerator throughput. A rebuilt bitstream and the host
reference-vector board gate remain required before any board claim.

## Phase 3: ECO/PERF Evidence - WFI CLOSED IN SIMULATION; BOARD/ENERGY OPEN

Implemented and simulated:

- `h3_power_manager` ECO/PERF policy and power-control register map.
- UART FIFO-level wake-up, CPU WFI behavior, and active/idle/ASCON-busy/wake
  counters.
- Same firmware/bitstream policy for ECO and PERF command selection.
- ECO now executes WFI only while RX is empty; PERF uses the same secure
  protocol but polls UART status. This creates distinct CPU switching
  workloads for counters and workload-derived Vivado power estimation.
- `uart_rx_pending = !rx_fifo_empty` is a wake-only CPU input, separate from
  interrupt dispatch. A directed CPU test proves it resumes after `WFI`
  without taking a trap. The end-to-end UART packet test proves firmware
  reaches WFI with an empty FIFO, then wakes and completes the secure frame.
- A 20 MHz/115200-baud simulation also passes the immediate stream 0 to stream
  1 replay after the initial WFI wake. This is board-rate simulation, not a
  PYNQ-Z2 result.
- `gateway_client.py --repeat 100 --inter-request-ms 100` verifies every
  transaction against the local ASCON reference and uses a unique incremented
  nonce for each crypto request; it is the required host command for the WFI
  board gate.

The currently accepted board image still contains the earlier polling
firmware, so its measured `idle=0` in both ECO and PERF remains expected.
The new WFI path is simulation evidence only until a rebuilt PYNQ-Z2 artifact
passes the repeated-packet board gate. Thus `POWER_MODE` and metrics are
functionally proven, but the ECO energy-saving behavior is not.

Still required:

- Workload-derived VCD/SAIF and Vivado power analysis.
- Rebuild/program the 20 MHz board image and pass at least 100 repeated UART
  transactions with idle gaps, requiring nonzero `idle_cycles` in ECO.
- PMOD busy duty-cycle and end-to-end UART latency on board.
- Optional external current measurement for energy-per-packet.

The permitted low-power claim today is reduced RTL activity while idle, not
FPGA power gating, DVFS, ASIC retention, or measured board energy savings.

## Phase 4: Competition Demonstration Package - STARTED

The first stable live script is:

`sensor or MCU -> USB-UART -> PYNQ-Z2 -> ASCON direct packet -> laptop server`

Required final artifacts are the bitstream, XDC, firmware ELF/HEX, host test,
Vivado reports, simulation logs, and a measurement table that keeps ASCON/DMA
throughput separate from UART transport latency.

The live minimum acceptance result has passed: `PASS` for normal traffic and
`TAG_FAIL` with no plaintext for a tampered decrypt. Remaining package work is
the ESP32 sensor producer, a laptop dashboard, a payload/nonce schema,
measurement tables, and a reproducible demo script.
