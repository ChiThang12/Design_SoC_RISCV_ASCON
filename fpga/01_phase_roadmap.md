# 01 - Four-Phase FPGA Roadmap

## Phase 1 - UART Boot And Board Bring-Up

Goal: prove the selected H3 SoC can run on PYNQ-Z2 and communicate with the
laptop.

Scope:

- use the canonical `h3_core/rtl/h3_soc_top.v` and
  `h3_core/filelists/h3_core_rtl.f`
- generate a PYNQ-Z2 wrapper for the H3 SoC
- add real PYNQ-Z2 XDC pin constraints
- run 100 MHz clock
- connect external USB-UART to PMOD
- boot firmware with the chosen bootloader path
- print `HELLO` / `PASS`

Acceptance:

```text
Board UART output: HELLO
Board UART output: PASS
```

Artifacts:

- Vivado project/build script
- bitstream
- UART log
- notes for jumper wiring

## Phase 2 - Fixed ASCON KAT On FPGA

Goal: prove the board can run one deterministic ASCON known-answer test.

Scope:

- firmware writes key, nonce, plaintext, AD if needed
- firmware starts ASCON through MMIO
- firmware reads ciphertext/tag/status
- firmware compares against embedded golden values
- UART prints `ASCON_KAT PASS`

Acceptance:

```text
ASCON_KAT PASS
cycles=<number>
status=0
```

Artifacts:

- firmware source
- expected golden vector
- UART log
- optional PMOD busy pulse trace

## Phase 3 - Host Payload Exchange

Goal: laptop sends payload, FPGA encrypts/decrypts, host verifies with software
reference.

Scope:

- Python host agent
- boot protocol with `LOAD`, `READ`, `RUN`, CRC
- application protocol with sequence number, context id, nonce, AD, payload
- stop-and-wait framing first
- payload sizes: 1 KiB and 8 KiB
- host computes ASCON reference and verifies ciphertext/tag

Acceptance:

```text
payload=1024 verify=PASS
payload=8192 verify=PASS
```

Artifacts:

- host Python CLI
- CSV log
- serial transcript
- reproduced KAT and random tests

## Phase 4 - Dashboard And Independent Measurement

Goal: produce a competition-grade demo with visible smart-city workload and
independent timing evidence.

Scope:

- dashboard with four smart-city sensor streams
- 2 contexts first; 4 contexts only after RTL support is implemented and tested
- tamper injection
- zeroize test
- optional MCU/logic-analyzer measurement from PMOD pins
- separate tables for internal cycles, PMOD busy timing, UART latency, and
  effective throughput

Acceptance:

```text
dashboard verify=PASS
tamper tag_fail=PASS
zeroize=PASS
csv_log=created
```

Artifacts:

- dashboard screenshots/video
- CSV report
- MCU JSON log if MCU is used
- fallback prerecorded demo data

## Recommended Order

Do not start phase 4 before phase 2 is stable on board.

The most convincing path is:

1. HELLO on UART
2. ASCON KAT PASS
3. Host payload verify PASS
4. PMOD busy/done/tag_fail outputs
5. Dashboard
6. MCU independent measurement
