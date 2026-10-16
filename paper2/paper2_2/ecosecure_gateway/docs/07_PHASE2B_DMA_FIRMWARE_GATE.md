# Phase 2B DMA Firmware Gate

Phase 0 proves the ASCON/DMA datapath at 1 KiB and 8 KiB. It does **not**
prove that a UART frame of that size is handled by firmware. This gate keeps
the two claims separate.

## Status: Closed In Simulation, Open On Board

The firmware now reserves DMEM buffers and has distinct `OP_DMA_ENCRYPT=5`
and `OP_DMA_DECRYPT=6` handlers with a 16-bit frame length. The stable
bring-up regression remains the 1--16 byte direct-register protocol.

`tb_h3_firmware_dma_packet.v` is parameterized for 1 KiB and 8 KiB complete
round trips. It captures FIFO push/pop bytes and an independent physical UART
receiver, then validates frame length, data, tag byte order, and CRC. The
final regressions pass encrypt, valid decrypt, and tampered decrypt:

- 1 KiB under Icarus at 23.547 ms simulation time.
- 8 KiB under Verilator at 184 ms simulation time.

The test remains outside `run_phase0_regression.sh` because its UART-timed
large-frame execution is intentionally much longer than the Phase 0 suite.

## Current Boundary

The stable board protocol is still the 1--16 byte register-direct ASCON path.
Long-frame opcodes 5/6 are simulation-verified but are not yet a board-demo
feature; their UART latency or packet result must not be called a DMA
benchmark.

The RTL DMA control plane already exposes the required contract at the ASCON
base address (`0x2000_0000`):

| Register | Offset | Phase 2B use |
| --- | --- | --- |
| `CTRL` | `0x020` | Set DMA enable and issue start. |
| `DMA_SRC` | `0x100` | DMEM source buffer address. |
| `DMA_DST` | `0x104` | DMEM destination buffer address. |
| `DMA_LEN` | `0x108` | Payload byte count, 1024 or 8192. |
| `DMA_BURST` | `0x114` | Explicit tested burst setting. |
| `STATUS` | `0x004` | Poll or interrupt on DMA done/error. |

The SoC maps DMEM at `0x1000_0000`, with a 64 KiB configured address range.
The linker reserves aligned `.dma_buffers` in DMEM: 8 KiB input and 8208 B
output, with the stack at the top of DMEM and an overlap assertion.

## Required Implementation

1. Keep the existing `.dma_buffers` DMEM reservation non-overlapping: `8192`
   bytes input and `8208` bytes output for encrypt (ciphertext plus tag).
2. Keep the distinct long-payload opcodes and preserve the 1--16 byte
   register-direct protocol byte-compatible for board bring-up.
3. Keep the long-frame parser, DMEM staging, source/destination/length/burst,
   and DMA start implementation under the 1 KiB/8 KiB regression.
4. For decrypt, stage the received tag in the ASCON tag-input registers and
   return no payload on a DMA authentication failure. Confirm the destination
   buffer remains unchanged before responding.
5. Return ciphertext and tag in framed chunks; UART transfer time is recorded
   separately from `busy` cycles and DMA completion cycles.
6. `gateway_client.py` verifies 1 KiB and 8 KiB with the local ASCON
   reference via `--dma-length`; the firmware-level UART testbench covers both
   sizes plus a tampered decrypt.
7. Add and pass a long UART TX/RX loopback regression at the board baud rate
   before relying on a serial response larger than the 128-byte TX FIFO.

## Closure Evidence

Phase 2B is closed only when all of these are true:

- Firmware UART simulation verifies 1 KiB and 8 KiB encrypt/decrypt outputs,
  response CRCs, and `TAG_FAIL` with zero plaintext on tampering. **Closed.**
- `tb_ascon_dma_pipeline_tput` remains green at 1 KiB and 8 KiB.
- The PYNQ-Z2 host test passes the same vectors after Phase 1 timing closure.
- Board report distinguishes DMA cycles/throughput from serial transport.

## Board Commands

After programming a rebuilt, timing-clean artifact, retain the full host log
for the following commands. Use the port name appropriate to the host:

```bash
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 1024 --timeout 20
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 1024 --decrypt --timeout 20
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 1024 --tamper-decrypt --timeout 20
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 8192 --timeout 60
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 8192 --decrypt --timeout 60
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 8192 --tamper-decrypt --timeout 60
```

Every valid command must verify the complete payload against the local ASCON
reference. Every tampered decrypt must return `TAG_FAIL` with zero data.
