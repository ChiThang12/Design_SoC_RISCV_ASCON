#!/usr/bin/env python3
"""Generate reproducible NIST Ascon-AEAD128 boundary vectors for RTL tests."""
from pathlib import Path
import ascon

LENGTHS = (0, 1, 15, 16, 17, 32)
KEY = bytes(range(16))
NONCE = bytes(range(16, 32))


def bytes_for(length: int, seed: int) -> bytes:
    return bytes((seed + index) & 0xFF for index in range(length))


def field(value: bytes) -> str:
    return value.hex().upper() if value else "0"


def main() -> None:
    destination = Path(__file__).resolve().parents[1] / "tb" / "nist_aead_boundary_vectors.hex"
    with destination.open("w", encoding="ascii") as output:
        output.write("// AD_LEN MSG_LEN ENC_DEC KEY NONCE AD INPUT EXPECTED TAG\n")
        for ad_length in LENGTHS:
            for message_length in LENGTHS:
                ad = bytes_for(ad_length, 0xA0)
                plaintext = bytes_for(message_length, 0x10)
                encrypted = ascon.ascon_encrypt(KEY, NONCE, ad, plaintext, "Ascon-AEAD128")
                ciphertext, tag = encrypted[:-16], encrypted[-16:]
                output.write(
                    f"{ad_length} {message_length} 0 {field(KEY)} {field(NONCE)} "
                    f"{field(ad)} {field(plaintext)} {field(ciphertext)} {field(tag)}\n"
                )
                output.write(
                    f"{ad_length} {message_length} 1 {field(KEY)} {field(NONCE)} "
                    f"{field(ad)} {field(ciphertext)} {field(plaintext)} {field(tag)}\n"
                )


if __name__ == "__main__":
    main()
