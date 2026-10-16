#!/usr/bin/env python3
"""Generate a NIST Ascon-AEAD128 vector for the 8x8 DMA image regression."""
import sys, os, time
sys.path.insert(0, os.path.dirname(__file__))
import ascon as L

KEY   = bytes.fromhex("000102030405060708090a0b0c0d0e0f")
NONCE = bytes.fromhex("101112131415161718191a1b1c1d1e1f")
AD_CASES = tuple(bytes(range(0xA0, 0xA0 + length))
                 for length in (0, 1, 15, 16, 17, 32))

# 8x8 grayscale gradient — 64 bytes
IMAGE = bytes([(r * 8 + c) * 4 % 256 for r in range(8) for c in range(8)])

def ascon_nist_encrypt(key, nonce, ad, plaintext):
    """Return ciphertext and tag using the NIST Ascon-AEAD128 contract."""
    encrypted = L.ascon_encrypt(key, nonce, ad, plaintext, "Ascon-AEAD128")
    return encrypted[:-16], encrypted[-16:]


# 1. Encrypt once using the same 16-byte rate as the RTL.
ct, tag = ascon_nist_encrypt(KEY, NONCE, AD_CASES[0], IMAGE)

# 2. Benchmark: N lần, tính avg µs và MB/s
N = 5000
for _ in range(100): ascon_nist_encrypt(KEY, NONCE, AD_CASES[0], IMAGE)  # warmup
t0 = time.perf_counter()
for _ in range(N): ascon_nist_encrypt(KEY, NONCE, AD_CASES[0], IMAGE)
elapsed = time.perf_counter() - t0
avg_us  = elapsed / N * 1e6
tput_mb = len(IMAGE) / (elapsed / N) / 1e6

# 3. In kết quả
print(f"IMAGE  : {IMAGE.hex().upper()}")
print(f"CT     : {ct.hex().upper()}")
print(f"TAG    : {tag.hex().upper()}")
print(f"SW time: {avg_us:.3f} µs/op  ({tput_mb:.2f} MB/s = {tput_mb*8:.1f} Mbps)")

# 4. Ghi test vector
out = os.path.join(os.path.dirname(__file__), "..", "..", "pic_test_vectors.hex")
out = os.path.normpath(out)
with open(out, "w") as f:
    f.write("// NIST Ascon-AEAD128 DMA image test vector\n")
    f.write("// Format: HW_MODE KEY NONCE AD_LEN AD PT_LEN PT CT TAG\n")
    f.write("// Image: 8x8 grayscale, 64 bytes | rate=16 bytes, pb=8, pa=12\n")
    for ad in AD_CASES:
        case_ct, case_tag = ascon_nist_encrypt(KEY, NONCE, ad, IMAGE)
        f.write(
            f"0 {KEY.hex().upper()} {NONCE.hex().upper()} "
            f"{len(ad):04X} {(ad.hex().upper() or '00')} "
            f"0040 {IMAGE.hex().upper()} "
            f"{case_ct.hex().upper()} {case_tag.hex().upper()}\n"
        )
        f.write(
            f"2 {KEY.hex().upper()} {NONCE.hex().upper()} "
            f"{len(ad):04X} {(ad.hex().upper() or '00')} "
            f"0040 {IMAGE.hex().upper()} "
            f"{case_ct.hex().upper()} {case_tag.hex().upper()}\n"
        )
print(f"Written: {out}")
