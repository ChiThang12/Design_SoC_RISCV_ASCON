# EcoSecure Gateway Host Client

Internal protocol/package codename: `H3`.

`gateway_client.py` emits the Phase 2 UART encryption request and verifies the
returned ciphertext/tag with the repository's local Ascon-AEAD128 reference.

```bash
python3 h3_host/gateway_client.py --dry-run
python3 h3_host/gateway_client.py --port /dev/ttyUSB0
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --power-mode perf
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --metrics
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --clear-metrics
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --decrypt
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --tamper-decrypt
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --repeat 100 --inter-request-ms 100
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 1024 --timeout 20
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --dma-length 8192 --decrypt --timeout 60
```

The board uses 115200 baud, 8N1. Install `pyserial` only for physical UART
operation. The protocol and status values are defined in `h3_fw/README.md`.

`--decrypt` derives a valid ciphertext/tag from the local ASCON reference and
requires the board to recover the requested plaintext. `--tamper-decrypt`
uses the same vector but flips one tag bit; it passes only when the board
returns `TAG_FAIL` with zero response data.

`--repeat` verifies every transaction and increments the 128-bit nonce for
each encryption/decryption request. Use `--inter-request-ms` to exercise the
idle-to-WFI wake path without reusing a nonce.

`--dma-length 1024` or `8192` uses the 16-bit-length DMA protocol (opcodes 5
and 6). It sends the deterministic byte pattern `00, 01, ...`, then verifies
the entire response against the local ASCON reference. `--decrypt` and
`--tamper-decrypt` apply to DMA mode as well. UART transport time remains
separate from DMA/core throughput.
