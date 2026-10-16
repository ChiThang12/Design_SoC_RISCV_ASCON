#!/usr/bin/env python3
"""Protocol-level checks for the repeat-capable board client."""
from __future__ import annotations

import contextlib
import importlib.util
import io
from pathlib import Path
import sys
import types
import unittest


CLIENT_PATH = Path(__file__).resolve().parents[1] / "gateway_client.py"
SPEC = importlib.util.spec_from_file_location("gateway_client_under_test", CLIENT_PATH)
assert SPEC is not None and SPEC.loader is not None
CLIENT = importlib.util.module_from_spec(SPEC)
sys.modules[SPEC.name] = CLIENT
SPEC.loader.exec_module(CLIENT)


class FakeSerial:
    writes: list[bytes] = []

    def __init__(self, *_args, **_kwargs):
        self.rx = bytearray()

    def __enter__(self):
        return self

    def __exit__(self, *_args):
        return False

    def reset_input_buffer(self):
        self.rx.clear()

    def write(self, frame: bytes):
        self.writes.append(frame)
        body = frame[1:-2]
        stream, opcode = body[:2]
        is_dma = opcode in (CLIENT.OP_DMA_ENCRYPT, CLIENT.OP_DMA_DECRYPT)
        length_width = 2 if is_dma else 1
        length = int.from_bytes(body[2:2 + length_width], "big")
        nonce_start = 2 + length_width
        nonce = body[nonce_start:nonce_start + 16]
        payload = body[nonce_start + 16:nonce_start + 16 + length]
        self.assertEqual(CLIENT.crc16_ccitt(body), int.from_bytes(frame[-2:], "big"))
        if opcode not in (CLIENT.OP_ENCRYPT, CLIENT.OP_DMA_ENCRYPT, CLIENT.OP_DMA_DECRYPT):
            raise AssertionError(f"unexpected fake-serial opcode: {opcode}")
        reference = CLIENT.load_reference(Path(CLIENT.__file__).resolve().parent)
        key = bytes(range(16))
        header = bytes([CLIENT.RESP_OK, stream, opcode]) + length.to_bytes(length_width, "big")
        if opcode in (CLIENT.OP_ENCRYPT, CLIENT.OP_DMA_ENCRYPT):
            response_body = header + reference.ascon_encrypt(key, nonce, b"", payload)
        else:
            tag = body[nonce_start + 16 + length:nonce_start + 16 + length + 16]
            plaintext = reference.ascon_decrypt(key, nonce, b"", payload + tag)
            if plaintext is None:
                raise AssertionError("fake serial received an invalid decrypt vector")
            response_body = header + plaintext
        self.rx.extend(bytes([CLIENT.SOF_RESPONSE]) + response_body +
                       CLIENT.crc16_ccitt(response_body).to_bytes(2, "big"))

    def read(self, count: int) -> bytes:
        result = bytes(self.rx[:count])
        del self.rx[:count]
        return result

    @staticmethod
    def assertEqual(left, right):
        if left != right:
            raise AssertionError(f"fake serial assertion failed: {left!r} != {right!r}")


class GatewayClientRepeatTest(unittest.TestCase):
    def test_repeat_encrypt_uses_unique_nonces_and_verifies_all_responses(self):
        FakeSerial.writes = []
        original_serial = sys.modules.get("serial")
        original_argv = sys.argv
        sys.modules["serial"] = types.SimpleNamespace(Serial=FakeSerial)
        sys.argv = ["gateway_client.py", "--port", "fake", "--repeat", "3"]
        try:
            with contextlib.redirect_stdout(io.StringIO()) as output:
                self.assertEqual(CLIENT.main(), 0)
            self.assertIn("PASS 3 verified transaction(s) completed", output.getvalue())
        finally:
            sys.argv = original_argv
            if original_serial is None:
                del sys.modules["serial"]
            else:
                sys.modules["serial"] = original_serial

        nonces = [frame[4:20] for frame in FakeSerial.writes]
        self.assertEqual(len(FakeSerial.writes), 3)
        self.assertEqual(len(set(nonces)), 3)
        self.assertEqual(int.from_bytes(nonces[1], "big"), int.from_bytes(nonces[0], "big") + 1)
        self.assertEqual(int.from_bytes(nonces[2], "big"), int.from_bytes(nonces[1], "big") + 1)

    def test_dma_encrypt_reads_16_bit_length_and_verifies_response(self):
        FakeSerial.writes = []
        original_serial = sys.modules.get("serial")
        original_argv = sys.argv
        sys.modules["serial"] = types.SimpleNamespace(Serial=FakeSerial)
        sys.argv = ["gateway_client.py", "--port", "fake", "--dma-length", "1024"]
        try:
            with contextlib.redirect_stdout(io.StringIO()) as output:
                self.assertEqual(CLIENT.main(), 0)
            self.assertIn("PASS 1 verified transaction(s) completed", output.getvalue())
        finally:
            sys.argv = original_argv
            if original_serial is None:
                del sys.modules["serial"]
            else:
                sys.modules["serial"] = original_serial

        self.assertEqual(FakeSerial.writes[0][2], CLIENT.OP_DMA_ENCRYPT)
        self.assertEqual(int.from_bytes(FakeSerial.writes[0][3:5], "big"), 1024)

    def test_dma_decrypt_reads_16_bit_length_and_verifies_plaintext(self):
        FakeSerial.writes = []
        original_serial = sys.modules.get("serial")
        original_argv = sys.argv
        sys.modules["serial"] = types.SimpleNamespace(Serial=FakeSerial)
        sys.argv = ["gateway_client.py", "--port", "fake", "--dma-length", "1024", "--decrypt"]
        try:
            with contextlib.redirect_stdout(io.StringIO()) as output:
                self.assertEqual(CLIENT.main(), 0)
            self.assertIn("PASS 1 verified transaction(s) completed", output.getvalue())
        finally:
            sys.argv = original_argv
            if original_serial is None:
                del sys.modules["serial"]
            else:
                sys.modules["serial"] = original_serial

        self.assertEqual(FakeSerial.writes[0][2], CLIENT.OP_DMA_DECRYPT)
        self.assertEqual(int.from_bytes(FakeSerial.writes[0][3:5], "big"), 1024)


if __name__ == "__main__":
    unittest.main()
