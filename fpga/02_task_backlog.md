# 02 - FPGA Task Backlog

Each task should be tracked independently. A task is done only when its
acceptance criterion is met and a log/artifact is retained.

## P0 - Bring-Up Blockers

| ID | Task | Acceptance |
| --- | --- | --- |
| P0-1 | Maintain the PYNQ-Z2 wrapper for canonical `h3_core/rtl/h3_soc_top.v` | Wrapper compiles with the canonical H3 SoC |
| P0-2 | Add PYNQ-Z2 XDC pin constraints | Clock, reset, UART, and debug pins have PACKAGE_PIN + IOSTANDARD |
| P0-3 | Decide clock source and reset path | 100 MHz clock reaches SoC; reset is stable and documented |
| P0-4 | Generate Vivado project from H3 tree | `create_project.tcl` adds the H3 RTL, not root `soc_top.v` |
| P0-5 | Run synthesis | Vivado synthesis completes |
| P0-6 | Run implementation | Timing report and utilization report are archived |
| P0-7 | Program board and observe UART | Board prints `HELLO` / `PASS` |

## P1 - ASCON Board Correctness

| ID | Task | Acceptance |
| --- | --- | --- |
| P1-1 | Add fixed ASCON KAT firmware | Board prints `ASCON_KAT PASS` |
| P1-2 | Read cycle counter around ASCON operation | UART prints nonzero cycles |
| P1-3 | Add context 0 / context 1 smoke test | Board proves context outputs do not overwrite each other |
| P1-4 | Add fail-closed decrypt smoke test | Tampered tag returns failure and no plaintext release |
| P1-5 | Add zeroize smoke test | Zeroize clears key state and next use requires reconfiguration |

## P2 - Host Protocol

| ID | Task | Acceptance |
| --- | --- | --- |
| P2-1 | Implement boot command framing | `PING`, `LOAD`, `READ`, `RUN` work over UART |
| P2-2 | Add CRC to boot chunks | Bad CRC causes NACK; good CRC causes ACK |
| P2-3 | Implement host Python loader | Firmware image loads and readback verifies |
| P2-4 | Implement app frame parser in firmware | `ENC` request returns ciphertext/tag/status |
| P2-5 | Add host ASCON reference verify | Host prints `verify=PASS` for 1 KiB and 8 KiB |

## P3 - Measurement Outputs

| ID | Task | Acceptance |
| --- | --- | --- |
| P3-1 | Export `busy` to PMOD | Logic analyzer sees pulse during ASCON operation |
| P3-2 | Export `done` to PMOD | Done pulse aligns with UART status |
| P3-3 | Export `tag_fail` to PMOD/LED | Tamper test toggles pin/LED |
| P3-4 | Export `context_id` debug pin(s) | Pin value matches selected context during operation |
| P3-5 | Add CSV logging | Each packet logs seq, len, ctx, cycles, status, verify |

## P4 - Competition Demo

| ID | Task | Acceptance |
| --- | --- | --- |
| P4-1 | Build smart-city host workload | Air, parking, water, street-light streams run |
| P4-2 | Add dashboard | Dashboard shows PASS/FAIL, cycles, throughput, context |
| P4-3 | Add tamper controls | Dashboard can inject tamper and observe `tag_fail` |
| P4-4 | Add benchmark mode | Firmware repeats N operations on DMEM buffer and reports cycles |
| P4-5 | Add soak test | 30-minute run has no lost packets or hangs |
| P4-6 | Add demo fallback data | CSV replay/video is available if hardware setup fails |

## Deferred Until After Stable Demo

| ID | Task | Reason |
| --- | --- | --- |
| D1 | Extend from 2 contexts to 4 contexts | Useful story improvement, but not needed for first board proof |
| D2 | MCU independent measurement | Strong, but phase 2 after board KAT and host verify |
| D3 | Full root-level SoC FPGA flow | Larger integration story, but distracts from H3 CPU+ASCON demo |
| D4 | Power measurement | Needs post-implementation and/or board measurement |
