# ASCON IP Implementation Status

**Updated:** 2026-09-12
**Scope:** Multi-Context ASCON IP and the H3 Green Secure Edge Gateway demonstration.

## Decision baseline

The demonstration is a laptop host communicating with an FPGA SoC. The host generates smart-city sensor workloads; the SoC uses the RISC-V control plane and ASCON DMA engine to authenticate/encrypt memory buffers. The technical claim is a **memory-to-memory, pipelined, multi-context secure edge gateway**, not only an ASCON core.

| Source tree | Role | Status |
| --- | --- | --- |
| Design_SoC_RISCV_ASCON/ascon | H3 implementation and verified high-throughput reference | Active reference |
| Multi-Context ASCON Accelerator/ascon | IP delivery tree being synchronized and hardened | In progress |

No throughput result may be presented as an FPGA measurement until it is rerun after synthesis/place-and-route and board validation.

## Completed and measured

| ID | Work item | Status | Evidence / measured result |
| --- | --- | --- | --- |
| C1 | Two-bank context register file and active-context latch | Done |test_dualcore_h3_context: PASS; contexts are independent |
| C2 | Firmware-visible context switching | Done | RTL select latency: 1 cycle; firmware-visible interval: 36 cycles |
| C3 | DMA-to-core 128-bit payload interface | Done in H3 reference; delivery tree synchronized | Four 32-bit words feed one 128-bit ASCON input block |
| C4 | Read-ahead payload skid buffer | Done in H3 reference; delivery tree synchronized | Valid holds until core consumption; no one-cycle loss |
| C5 | 64-bit DMA write FIFO path | Done in H3 reference; delivery tree synchronized | Removes 32-bit serialization before 64-bit AXI write beat |
| C6 | Deep FIFO high-throughput configuration | Done in H3 reference; delivery tree synchronized | RD FIFO = 512 x 64-bit, WR FIFO = 1024 x 64-bit |
| C7 | Core-only block-rate characterization | Done | 4-cycle output gap; 4,096 B core test = 4,250.06 Mbps at 100 MHz |
| C8 | Sustained DMA-core-memory benchmark | Done | 8,192 B = 2,989.78 Mbps at 100 MHz, RTL simulation |
| C9 | Coherent full-SoC packet benchmark | Done for 128 B and 256 B | 1,329.87 Mbps and 1,600.00 Mbps at 100 MHz |
| C10 | CPU-register-to-IP comparison | Done | Sustained DMA design is 4.48x to 6.54x faster for 128 B to 8 KiB |

## Release-gate tasks

The following ten tasks are the release gate for a credible ASCON IP. Status means actual RTL/test status, not an intention.

Validation note (2026-09-13): the dual-core context benchmark and active-context trace pass. The delivery-tree AXI regression passes 161 checks, including backpressure, W-before-AW, invalid alignment/size/burst, early/late `WLAST` `SLVERR`, reset during an accepted write, and ZEROIZE scrubbing a pending unauthenticated decrypt result. The directed DMA regression passes 76 checks, including read/write error injection, soft reset in flight, active-context latching, and fail-closed DMA decrypt. The sustained DMA regression passes seven payloads from 128 B through 8 KiB with no FIFO error/underflow. The reproducible core NIST boundary regression passes 74 checks: encrypt/decrypt for every AD/message combination of `0,1,15,16,17,32` bytes plus tag/ciphertext tamper rejection. The DMA image regression passes 24 checks: encrypt and decrypt over all six AD lengths with 64-byte payload/tag golden comparisons. Full-SoC firmware passes no-AD, 8-byte AD, zeroize, and independent CPU-direct encrypt, decrypt, and tampered-tag rejection KATs for every length 1 through 16 B. CPU and DMA decrypt are fail-closed: plaintext is held until tag authentication passes. The remaining work is verification-quality assertions/coverage and physical FPGA implementation, not a known P0/P1 functional failure.

| ID | Required work | Status now | Acceptance criterion |
| --- | --- | --- | --- |
| P0-1 | Full 128-bit DMA input and 128-bit core output mapping | Closed | Core NIST boundary KAT: 74 PASS; DMA AD matrix: 24 PASS |
| P0-2 | Read-ahead DMA/core pipeline and backpressure-safe handshake | Closed in directed simulation | 128 B through 8 KiB pipeline regression: 7 PASS, no timeout/FIFO error, 4-cycle maximum output gap |
| P0-3 | 64-bit write FIFO and deep FIFOs | Closed in directed simulation | No FIFO error/underflow for 128 B, 256 B, 512 B, 1 KiB, 2 KiB, 4 KiB, or 8 KiB |
| P0-4 | DMA/core-only sustained benchmark | Closed in simulation | CSV sweep covers 128 B through 8 KiB after DMA error and fail-closed changes |
| P1-1 | Canonical mode contract | Closed | One exposed NIST Ascon-AEAD128 profile; MODE bit 1 selects encrypt/decrypt |
| P1-2 | AD DMA is 128-bit and phase-aligned with payload | Closed | Encrypt/decrypt DMA KATs pass for AD lengths 0, 1, 15, 16, 17, and 32 B |
| P1-3 | Multi-context claim matches RTL | Partially done | Claim banked configuration context until full 320-bit crypto-state save/restore exists and is tested |
| P1-4 | Key-material protection | Closed at IP/SoC regression scope | Key registers are write-only/read as zero; full-SoC zeroize clears both banks and restarts from the zero state; AXI regression proves ZEROIZE aborts active core/DMA and scrubs pending unauthenticated plaintext |
| P1-5 | AXI protocol/error closure | Closed in directed simulation | AXI regression passes 161 checks, including invalid sidebands, WLAST errors, backpressure, and reset during an accepted write |
| P1-6 | Functional verification closure | Closed for directed P0/P1 matrix | Core KAT 74 PASS; DMA AD matrix 24 PASS; DMA stress 7 PASS through 8 KiB; full-SoC CPU direct encrypt/decrypt/tamper matrix is 48 PASS for 1-16 B plus no-AD, AD, and zeroize firmware |

## Historical performance baseline

These values are RTL simulation results recorded before the delivery-tree regression described above. They are not current release measurements, nor FPGA board measurements.

| Payload | DMA/core-only cycles | Sustained throughput | CPU-register-to-IP throughput | Measured speedup |
| ---: | ---: | ---: | ---: | ---: |
| 128 B | 50 | 2,048.00 Mbps | 457.14 Mbps | 4.48x |
| 256 B | 84 | 2,438.10 Mbps | 457.14 Mbps | 5.33x |
| 512 B | 152 | 2,694.74 Mbps | 457.14 Mbps | 5.90x |
| 1,024 B | 288 | 2,844.44 Mbps | 457.14 Mbps | 6.22x |
| 2,048 B | 560 | 2,925.71 Mbps | 457.14 Mbps | 6.40x |
| 4,096 B | 1,104 | 2,968.12 Mbps | 457.14 Mbps | 6.49x |
| 8,192 B | 2,192 | 2,989.78 Mbps | 457.14 Mbps | 6.54x |

The CPU baseline is **CPU-register-to-ASCON-IP**, not a pure software ASCON implementation. A true RISC-V software reference is still required.

## Execution order

1. Freeze and regression-test P0-1 through P0-4 in the delivery tree.
2. Close P1-1 and P1-2 before claiming standards-compliant AEAD DMA.
3. Add P1-4 and P1-5 so the IP has a defensible integration/security story.
4. Run P1-6 and retain logs, waveforms, KAT inputs, and CSV output as review artifacts.
5. Synthesize with target FPGA constraints; report Fmax, LUT/FF/BRAM, and estimated power.
6. Build the laptop-to-FPGA demonstration only after RTL and synthesis closure.

## Reporting rules

- Use the full-SoC coherent result for end-to-end application latency.
- Use the DMA/core-only result for sustained accelerator throughput.
- Never compare the DMA number to a software CPU number unless payload, clock, setup time, and correctness vectors are the same.
- State FIFO storage cost with throughput: the high-throughput configuration allocates 12 KiB total data buffering before implementation mapping.
