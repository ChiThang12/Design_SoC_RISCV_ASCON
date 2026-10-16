#!/usr/bin/env python3
"""Host-side protocol client and verifier for the H3 EcoSecure gateway."""
from __future__ import annotations

import argparse
import importlib.util
from pathlib import Path
import sys
import time

SOF_REQUEST = 0xA5
SOF_RESPONSE = 0x5A
OP_ENCRYPT = 0
OP_DECRYPT = 1
OP_POWER_MODE = 2
OP_METRICS = 3
OP_COUNTER_CLEAR = 4
OP_DMA_ENCRYPT = 5
OP_DMA_DECRYPT = 6
RESP_OK = 0
RESP_TAG_FAIL = 2
MAX_PAYLOAD = 16
DMA_LENGTHS = (1024, 8192)


def crc16_ccitt(data: bytes) -> int:
    crc = 0xFFFF
    for value in data:
        crc ^= value << 8
        for _ in range(8):
            crc = ((crc << 1) ^ 0x1021) & 0xFFFF if crc & 0x8000 else (crc << 1) & 0xFFFF
    return crc


def framed_request(stream: int, opcode: int, nonce: bytes, data: bytes, tag: bytes = b"") -> bytes:
    is_dma = opcode in (OP_DMA_ENCRYPT, OP_DMA_DECRYPT)
    if not 0 <= stream <= 3 or opcode not in (
        OP_ENCRYPT, OP_DECRYPT, OP_POWER_MODE, OP_METRICS, OP_COUNTER_CLEAR,
        OP_DMA_ENCRYPT, OP_DMA_DECRYPT,
    ):
        raise ValueError("stream or opcode is invalid")
    if len(nonce) != 16:
        raise ValueError("nonce must be 16 bytes")
    if is_dma:
        if len(data) not in DMA_LENGTHS:
            raise ValueError("DMA payload must be exactly 1024 or 8192 bytes")
        length = len(data).to_bytes(2, "big")
    else:
        if not 1 <= len(data) <= MAX_PAYLOAD:
            raise ValueError("direct payload must be 1..16 bytes")
        length = bytes([len(data)])
    if opcode in (OP_DECRYPT, OP_DMA_DECRYPT) and len(tag) != 16:
        raise ValueError("decrypt requires a 16-byte tag")
    body = bytes([stream, opcode]) + length + nonce + data + tag
    return bytes([SOF_REQUEST]) + body + crc16_ccitt(body).to_bytes(2, "big")


def read_exact(port, count: int, timeout_s: float) -> bytes:
    deadline = time.monotonic() + timeout_s
    result = bytearray()
    while len(result) < count and time.monotonic() < deadline:
        result += port.read(count - len(result))
    if len(result) != count:
        raise TimeoutError(f"expected {count} bytes, received {len(result)}")
    return bytes(result)


def read_response(port, timeout_s: float) -> tuple[int, int, int, bytes, bytes]:
    deadline = time.monotonic() + timeout_s
    while time.monotonic() < deadline:
        if port.read(1) == bytes([SOF_RESPONSE]):
            break
    else:
        raise TimeoutError("response SOF not received")
    header = read_exact(port, 3, timeout_s)
    status, stream, opcode = header
    length_bytes = read_exact(port, 2 if opcode in (OP_DMA_ENCRYPT, OP_DMA_DECRYPT) else 1, timeout_s)
    length = int.from_bytes(length_bytes, "big")
    data = read_exact(port, length, timeout_s)
    tag = read_exact(port, 16, timeout_s) if status == RESP_OK and opcode in (OP_ENCRYPT, OP_DMA_ENCRYPT) else b""
    received_crc = int.from_bytes(read_exact(port, 2, timeout_s), "big")
    if crc16_ccitt(header + length_bytes + data + tag) != received_crc:
        raise ValueError("response CRC mismatch")
    return status, stream, opcode, data, tag


def load_reference(root: Path):
    reference = root.parent / "src" / "ascon" / "SW_check" / "ascon.py"
    if not reference.is_file():
        raise RuntimeError(f"cannot find local ASCON reference: {reference}")
    spec = importlib.util.spec_from_file_location("h3_ascon_reference", reference)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"cannot load ASCON reference: {reference}")
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--port", help="USB-UART device, e.g. /dev/ttyUSB0")
    parser.add_argument("--stream", type=int, default=0)
    parser.add_argument("--payload", default="000102030405060708090a0b0c0d0e0f", help="hex, 1..16 bytes")
    parser.add_argument("--dma-length", type=int, choices=DMA_LENGTHS,
                        help="use DMA opcode 5/6 with an incrementing 1 KiB or 8 KiB payload")
    parser.add_argument("--nonce", default="101112131415161718191a1b1c1d1e1f", help="16-byte hex")
    parser.add_argument("--timeout", type=float, default=3.0)
    parser.add_argument("--repeat", type=int, default=1,
                        help="verified request count; crypto requests receive unique incremented nonces")
    parser.add_argument("--inter-request-ms", type=float, default=0.0,
                        help="idle gap after each request except the last")
    request_kind = parser.add_mutually_exclusive_group()
    request_kind.add_argument("--decrypt", action="store_true",
                              help="decrypt a locally generated valid ASCON vector")
    request_kind.add_argument("--tamper-decrypt", action="store_true",
                              help="send a decrypt vector with one tag bit flipped")
    request_kind.add_argument("--power-mode", choices=("eco", "perf"))
    request_kind.add_argument("--metrics", action="store_true")
    request_kind.add_argument("--clear-metrics", action="store_true")
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()
    if args.repeat < 1:
        parser.error("--repeat must be at least 1")
    if args.inter_request_ms < 0:
        parser.error("--inter-request-ms must not be negative")

    payload = bytes.fromhex(args.payload)
    if args.dma_length:
        payload = bytes(index & 0xFF for index in range(args.dma_length))
    nonce = bytes.fromhex(args.nonce)
    original_payload = payload
    request_opcode = OP_ENCRYPT
    root = Path(__file__).resolve().parent
    keys = (bytes(range(16)), bytes(range(16, 32)))
    reference = None

    if args.decrypt or args.tamper_decrypt:
        reference = load_reference(root)
        request_opcode = OP_DMA_DECRYPT if args.dma_length else OP_DECRYPT
    elif args.dma_length:
        request_opcode = OP_DMA_ENCRYPT
    if args.power_mode:
        request_opcode = OP_POWER_MODE
        payload = bytes([1 if args.power_mode == "eco" else 0])
        nonce = bytes(16)
    if args.metrics:
        request_opcode = OP_METRICS
        payload = b"\x00"
        nonce = bytes(16)
    if args.clear_metrics:
        request_opcode = OP_COUNTER_CLEAR
        payload = b"\x00"
        nonce = bytes(16)
    if request_opcode in (OP_ENCRYPT, OP_DECRYPT, OP_DMA_ENCRYPT, OP_DMA_DECRYPT):
        nonce_start = int.from_bytes(nonce, "big")
        if nonce_start + args.repeat > (1 << 128):
            parser.error("--repeat would wrap the 128-bit nonce")

    def transaction(index: int):
        transaction_nonce = nonce
        transaction_payload = payload
        transaction_tag = b""
        expected_plaintext = None
        expect_tag_fail = False
        if request_opcode in (OP_ENCRYPT, OP_DECRYPT, OP_DMA_ENCRYPT, OP_DMA_DECRYPT):
            transaction_nonce = (int.from_bytes(nonce, "big") + index).to_bytes(16, "big")
        if request_opcode in (OP_DECRYPT, OP_DMA_DECRYPT):
            assert reference is not None
            ciphertext_and_tag = reference.ascon_encrypt(
                keys[args.stream >> 1], transaction_nonce, b"", original_payload
            )
            transaction_payload = ciphertext_and_tag[:-16]
            transaction_tag = ciphertext_and_tag[-16:]
            if args.tamper_decrypt:
                transaction_tag = transaction_tag[:-1] + bytes([transaction_tag[-1] ^ 0x01])
                expect_tag_fail = True
            else:
                expected_plaintext = original_payload
        frame = framed_request(args.stream, request_opcode, transaction_nonce,
                               transaction_payload, transaction_tag)
        return (frame, transaction_nonce, transaction_payload, expected_plaintext,
                expect_tag_fail)

    if args.dry_run:
        for index in range(args.repeat):
            frame, _, _, _, _ = transaction(index)
            print(f"TX[{index + 1}/{args.repeat}] {frame.hex()}")
        return 0
    if not args.port:
        parser.error("--port is required unless --dry-run is used")

    try:
        import serial
    except ImportError as error:
        raise SystemExit("install pyserial to use a physical UART: pip install pyserial") from error

    with serial.Serial(args.port, 115200, timeout=0.05) as port:
        port.reset_input_buffer()
        for index in range(args.repeat):
            frame, transaction_nonce, transaction_payload, expected_plaintext, expect_tag_fail = transaction(index)
            print(f"TX[{index + 1}/{args.repeat}] {frame.hex()}")
            port.write(frame)
            try:
                status, stream, opcode, response_data, tag = read_response(port, args.timeout)
            except (TimeoutError, ValueError) as error:
                print(f"FAIL transaction {index + 1}/{args.repeat}: {error}")
                return 2
            if stream != args.stream or opcode != request_opcode:
                print(f"FAIL transaction {index + 1}/{args.repeat}: unexpected response header")
                return 2
            if expect_tag_fail:
                if status != RESP_TAG_FAIL or response_data or tag:
                    print("FAIL tampered decrypt must return TAG_FAIL with no plaintext")
                    return 3
            elif status != RESP_OK:
                print(f"FAIL transaction {index + 1}/{args.repeat}: status={status}")
                return 2
            elif request_opcode == OP_POWER_MODE and response_data != transaction_payload:
                print("FAIL board returned a different power mode")
                return 3
            elif request_opcode == OP_METRICS and len(response_data) != 16:
                print("FAIL metrics response has invalid length")
                return 3
            elif request_opcode == OP_COUNTER_CLEAR and response_data:
                print("FAIL counter-clear response must have empty payload")
                return 3
            elif request_opcode in (OP_DECRYPT, OP_DMA_DECRYPT) and (response_data != expected_plaintext or tag):
                print(f"FAIL expected plaintext={expected_plaintext.hex()}")
                return 3
            elif request_opcode in (OP_ENCRYPT, OP_DMA_ENCRYPT):
                if reference is None:
                    reference = load_reference(root)
                expected = reference.ascon_encrypt(keys[args.stream >> 1], transaction_nonce, b"", transaction_payload)
                if response_data + tag != expected:
                    print(f"FAIL expected={expected.hex()}")
                    return 3
            print(f"PASS transaction {index + 1}/{args.repeat}")
            if index + 1 < args.repeat and args.inter_request_ms:
                time.sleep(args.inter_request_ms / 1000.0)
    print(f"PASS {args.repeat} verified transaction(s) completed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
