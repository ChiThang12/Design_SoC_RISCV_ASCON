# 03 - Boot And Application Protocol

This file defines the target protocol for the final H3 board demo. The first
board bring-up may use a simpler temporary path, but the final demo target is
the command protocol below.

## Transport

- physical link: external USB-UART from laptop to PYNQ-Z2 PMOD
- voltage: 3.3 V
- common ground required
- first stable baud target: 115200 or 921600
- final baud target: as high as reliable on board

Use stop-and-wait first: send one frame, wait for one response.

## Bootloader Protocol

Required commands:

| Command | Direction | Purpose |
| --- | --- | --- |
| `PING` | host to FPGA | detect bootloader |
| `LOAD` | host to FPGA | write one firmware chunk |
| `READ` | host to FPGA | read back memory for verification |
| `RUN` | host to FPGA | release CPU at entry address |
| `RESET` | host to FPGA or DTR/reset pin | force return to bootloader |

Boot chunk fields:

```text
SOF | CMD | seq | addr | len | data | crc32
```

Boot response fields:

```text
SOF | status | seq | optional_data | crc32
```

Status values:

| Status | Meaning |
| --- | --- |
| `ACK` | command accepted |
| `NACK_CRC` | CRC mismatch |
| `NACK_ADDR` | invalid address |
| `NACK_LEN` | invalid length |
| `NACK_BUSY` | command received while not ready |

## Minimum Bootloader Milestones

1. `PING` returns `ACK`.
2. `LOAD` writes one 256-byte chunk.
3. `READ` returns that same chunk.
4. Full image load + readback CRC passes.
5. `RUN` starts firmware and firmware prints `HELLO`.

## Application Protocol

Application request:

```text
SOF | CMD | seq | ctx | sensor_id | mode | nonce | ad_len | payload_len | AD | payload | crc16
```

Application response:

```text
SOF | status | seq | ctx | cycles | out_len | ciphertext_or_plaintext | tag | crc16
```

Required app commands:

| Command | Purpose |
| --- | --- |
| `SET_KEY` | configure context key |
| `SET_NONCE` | configure nonce or nonce base |
| `ENC` | encrypt/authenticate one payload |
| `DEC` | decrypt/verify one payload |
| `ZEROIZE` | clear key/context state |
| `BENCH` | repeat operation N times on board buffer |

## Sequence Number Rule

Every request and response must carry `seq`.

The host, FPGA firmware, dashboard, and future MCU logs must use `seq` to join
measurements from the same packet.

## Nonce Rule

The host owns nonce allocation.

For ASCON AEAD, nonce reuse with the same key is forbidden. The host dashboard
must warn or reject a repeated `(context, key_id, nonce)` tuple.

## First Payload Targets

Use these before random testing:

| Test | Payload | Expected |
| --- | ---: | --- |
| Smoke | 16 B | `verify=PASS` |
| Packet | 1 KiB | `verify=PASS` |
| Benchmark | 8 KiB | `verify=PASS` |

## Tamper Test

The host flips one byte in ciphertext, AD, or tag and sends `DEC`.

Expected result:

```text
status=TAG_FAIL
plaintext_released=0
tag_fail_pin=1
```
