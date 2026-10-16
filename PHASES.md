# EcoSecure Gateway: Final Execution Phases

`H3` is the internal research codename retained in RTL and historical
benchmark names. This document defines the external project execution plan.

## Scope Freeze

H3 is a single-CPU smart-city sensor gateway. A sensor/MCU
sends a measurement over UART; firmware stages it in DMEM, selects one of two
physical ASCON contexts, starts ASCON/DMA, then returns ciphertext plus tag to
the laptop/server. Four logical streams map onto two physical contexts:
water/air use context 0; traffic/lighting use context 1.

The FPGA image has one active CPU. CPU0 fetches the BRAM firmware through a
deterministic direct-fetch bridge; the legacy instruction cache is optional
and disabled by default. Dual-core/MESI remains an archived research branch,
not a dependency of the competition demo. ECO/PERF is runtime policy in the
same bitstream, not FPGA power gating.

## Phase 0: RTL Closure And Simulation

Implement canonical RTL in `h3_core/rtl`: ASCON/DMA, two-context isolation,
fail-closed tag handling, UART FIFO-level WFI wake, `h3_power_manager`, and
power-control registers.

Simulate NIST AEAD KAT, boundary lengths, 1 KiB and 8 KiB DMA, context
alternation, tampered decrypt, UART, BRAM firmware load, and ECO/PERF counters.

**Pass gate:** all simulations pass; the regression includes NIST boundary
lengths, tampered authentication, DMA stress through 1 KiB and 8 KiB, and
`h3_soc_top` elaborates with
`ENABLE_CPU1=0`; firmware compiles and loads from BRAM exactly. No FPGA build
begins before this gate is green.

## Phase 1: PYNQ-Z2 Timing And Electrical Bring-Up

Build `h3_pynq_z2_top` with the supplied XDC and BRAM firmware image. Export
`busy`, stretched `done`, held `tag_fail`, and `cpu_wfi` on PMOD and LEDs.

Run Vivado at 50 MHz if necessary, then 75 MHz and 100 MHz. Archive
utilization, timing summary, and vectorless power reports at each frequency.

**Pass gate:** 100 MHz WNS >= 0 ns, with >= 0.5 ns desired margin; board clock
locks; USB-UART sees `HELLO KAT PASS`; PMOD debug signals work.

## Phase 2: Secure Packet Firmware

Run fixed ASCON KAT first, then implement the minimal protocol:
`SOF | stream_id | opcode | length | nonce | payload | [tag] | CRC16`.
Firmware validates the frame, maps stream ID to context 0/1, uses the
register-direct AEAD path for 1--16 byte sensor records, and returns
`status | ciphertext | [tag] | CRC16`. Decrypt authentication failure returns
`TAG_FAIL` with zero payload length.

**Pass gate:** server verifies all outputs against its ASCON reference.
Tampered decrypt reports `TAG_FAIL`, asserts PMOD `tag_fail`, and transmits no
plaintext. RTL simulation covers the normal NIST packet and a tampered tag.

## Phase 2B: DMA Payload Extension

Extend the verified UART control plane to stage 1 KiB and 8 KiB payloads in
DMEM and launch the existing ASCON DMA path. This phase is deliberately
separate: the current board-ready firmware must not claim DMA throughput until
the firmware-to-DMA contract, output retrieval, and host verification pass
end-to-end.

## Phase 3: ECO/PERF Evidence

Use one firmware binary with a `POWER_MODE` command. ECO executes `WFI` only
when the RX FIFO is empty; FIFO-level wake resumes the CPU when data is
pending. PERF uses the same protocol but polls UART status, creating a matched
higher-switching comparison workload.
Security settings, packet protocol, bitstream, and clock remain identical.

Measure firmware cycle counters, PMOD busy duty-cycle, workload-derived
SAIF/VCD Vivado power, and optionally external board current. Record UART
latency only as end-to-end latency, never as ASCON throughput.

**Pass gate:** for 64 B at 1 packet/s, ECO has lower active/busy duty cycle
than PERF/polling with identical ciphertext/tag. This is activity reduction,
not hardware clock gating. For 1 KiB and 8 KiB, report
stable ASCON/DMA cycles and throughput separately from UART transfer time.

## Phase 4: Competition Demonstration Package

Run live: sensor/MCU -> PYNQ UART -> ASCON/DMA -> laptop/server. Dashboard
shows stream, context, ciphertext/tag verification, `busy/done/tag_fail`,
mode, and metrics. Demonstrate normal traffic, context alternation, ECO
idle/wake-up, a PERF burst, and a tampered packet.

Deliver bitstream, exact firmware hex/ELF, host program, constraints, Vivado
reports, simulation logs, measurement tables, and a claim boundary between
FPGA-measured low-power evidence and ASIC-only techniques.

**Pass gate:** the repository reproduces the board demo; the server prints
`PASS` for normal traffic and `TAG_FAIL` for tampering.

## Explicitly Deferred

The `LOAD/READ/RUN/CRC` UART bootloader, second UART, external MCU energy
meter, and Cadence ASIC power flow begin only after Phase 4 is stable.
