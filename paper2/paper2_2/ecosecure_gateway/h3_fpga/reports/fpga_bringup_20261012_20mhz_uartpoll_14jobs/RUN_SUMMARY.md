# FPGA Bring-up Report: Repeated UART Transaction Fix

Date: 2026-10-12  
Target: PYNQ-Z2 `xc7z020clg400-1`, Vivado 2021.2  
Profile: `bringup_20` at 20 MHz; 14 requested build jobs

## Purpose

This image fixes the observed second-packet timeout. The prior firmware used
an edge-triggered UART RX interrupt to wake `WFI`; it could acknowledge the
only RX edge immediately before sleeping, leaving data in the FIFO without a
new edge to wake the CPU. The gateway now owns frame intake through continuous
FIFO polling, so an already-queued byte cannot be lost between transactions.

UART RX interrupt generation remains enabled for peripheral/power activity
accounting, but CPU external interrupts are intentionally disabled in this
functional bring-up firmware. Therefore this artifact must **not** be used to
claim CPU `WFI` energy savings. A level-safe wake protocol is required before
the ECO/WFI claim is re-enabled.

## Verification Before Bitstream

- Firmware build: PASS.
- Full UART packet regression: PASS: encrypt, tamper fail-closed, power mode,
  metrics, context 1, and CRC rejection.
- Physical-rate UART regression: PASS at 20 MHz with UART divisor 174
  (115200 baud), including an immediate `stream 0 -> stream 1` replay.
- `h3_fpga/scripts/preflight.sh`: PASS.

`stream 0` and `stream 1` intentionally map to physical ASCON context 0;
the replay specifically verifies that consecutive requests on one context do
not stall. `stream 2` remains the context-1 regression case.

## Implementation Result

- Bitstream: `D:\PRJ_SoC\fpga_soc_v2\h3_fpga\reports\fpga_bringup_20261012_20mhz_uartpoll_14jobs\ecosecure_gateway_pynq_z2.bit`
- SHA-256: `7b901c22370a2a22a531730227a2b0481588595a11873555645b1f944c0374dc`
- Post-route WNS: `+6.150 ns`; TNS: `0.000 ns`.
- Post-route WHS: `+0.014 ns`; THS: `0.000 ns`.
- `h3_clk_20mhz` WNS: `+8.462 ns`.
- Utilization: 30,075 LUTs, 20,455 FFs, 16 RAMB36, 4 DSP blocks.
- Vectorless estimate: 0.663 W total, 0.547 W dynamic, 0.116 W static.
- DRC: 0 errors, 38 warnings.

The power estimate is vectorless and includes Vivado's warning about reset
activity. It is an implementation estimate only, not a board-current result
or an ECO/PERF comparison.

## Remaining DRC Risk

The warnings include Zynq `PS7` absence (expected for this PL-only JTAG
bring-up) and `REQP-1839` asynchronous-reset paths into DMEM BRAM controls.
They do not block this UART functional test, but the async-reset issue remains
open before a final competition PPA claim.

## Board Test

1. Program the bitstream above, set SW0 to `0` for two seconds, then set it
   to `1`; observe `HELLO KAT PASS` at 115200 8N1.
2. Close PuTTY completely so it releases COM6.
3. Run the host commands below, one after another:

```bat
py -3 h3_host\gateway_client.py --port COM6 --stream 0 --timeout 10
py -3 h3_host\gateway_client.py --port COM6 --stream 1 --timeout 10
py -3 h3_host\gateway_client.py --port COM6 --stream 2 --timeout 10
```

Each encryption command must end with `PASS ciphertext/tag verified against
local ASCON reference`.

## Board Result

Observed on PYNQ-Z2 / COM6 after programming this image:

- Stream 0 and stream 1 encrypted successfully with context-0 ciphertext/tag.
- Stream 3 encrypted successfully with the distinct context-1 ciphertext/tag.
- Valid decrypt recovered `000102030405060708090a0b0c0d0e0f` on stream 0
  (context 0) and stream 3 (context 1).
- Tampered decrypt returned `status=2` (`TAG_FAIL`) with zero response data
  on stream 0 and stream 3; no candidate plaintext was emitted.
- Counter clear, PERF selection, ECO selection, and metrics requests returned
  valid framed responses.
- The measured `idle=0` in both modes is expected for this polling bring-up
  image. It confirms that this run is a functional control-plane result, not
  evidence of an ECO power reduction.
