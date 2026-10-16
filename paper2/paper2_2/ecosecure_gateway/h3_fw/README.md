# Firmware

`make` produces `build/h3_gateway.hex`, a BRAM image loaded by
`h3_soc_top.IMEM_INIT_FILE`. It is the board bring-up image: it selects ECO
mode, enables UART RX interrupts, runs the fixed NIST Ascon-AEAD128 self-test,
prints `HELLO KAT PASS`, then enters WFI only while the UART RX FIFO is empty.
The SoC supplies a separate FIFO-level wake signal, preventing the lost-wake
race of the former edge-triggered interrupt path.

`CTRL[4]` starts the hardware KAT. The ASCON slave locally loads the NIST
key/nonce/plaintext vector, waits for the core, and exposes the result in
`STATUS[11]` (`KAT_PASS`) or `STATUS[12]` (`KAT_FAIL`). This keeps boot proof
independent of a long sequence of CPU MMIO configuration writes.

The image validates reset, CPU, UART, interrupt/WFI routing, and the ASCON
KAT. It accepts direct AEAD packets from 1 to 16 bytes plus DMA packets of
exactly 1 KiB or 8 KiB. The `LOAD/READ/RUN/CRC` bootloader remains later.

## UART packet protocol

Request: `A5 | stream | opcode | length | nonce[16] | data[length] |
tag[16 if decrypt] | CRC16-CCITT`.

Response: `5A | status | stream | opcode | length | data[length] |
tag[16 if encrypt and status=OK] | CRC16-CCITT`. CRC starts at `stream` in a
request and at `status` in a response, initial value `FFFF`, polynomial
`1021`, MSB first. Streams 0/1 select context 0; streams 2/3 select context
1. Opcode 0 encrypts, opcode 1 decrypts, opcode 2 sets `POWER_CTRL[0]` from
the first payload byte (`1` ECO, `0` PERF), opcode 3 returns four big-endian
32-bit counters: active, idle, ASCON-busy, wake, and opcode 4 clears those
counters while preserving the selected power mode. A failed tag returns status
2 and zero data length, so candidate plaintext is never sent.

DMA opcode 5 (encrypt) and opcode 6 (decrypt) use a **big-endian 16-bit**
length field and accept exactly 1024 or 8192 bytes. Their response likewise
uses a 16-bit length. Opcode 5 appends a 16-byte tag on success; opcode 6
returns no plaintext on authentication failure.

| Status | Meaning |
| --- | --- |
| `0` | `OK` |
| `1` | `BAD_FRAME` (format, length, stream, opcode, or CRC rejected) |
| `2` | `TAG_FAIL` (no plaintext emitted) |
| `3` | `TIMEOUT` |

## Memory map

| Block | Base address |
| --- | --- |
| ASCON/DMA | `0x2000_0000` |
| SoC control and power counters | `0x3000_0000` |
| CLINT | `0x4000_0000` |
| UART | `0x5000_0000` |

Power-control registers are `POWER_CTRL=0x3000_0040` and the counters start at
`0x3000_0044`. Bit 0 of `POWER_CTRL` selects ECO (`1`) or PERF (`0`); bit 1
clears the counters.
