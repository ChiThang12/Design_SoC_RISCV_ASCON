# H3 Benchmark - Smart-City Secure Gateway

Run date: 2026-09-11

## Benchmark goal

The benchmark is designed for a smart-city multi-sensor gateway. It answers this question:

> When the gateway switches between secure sensor sessions, how much cheaper is H3 multi-context selection compared with reloading the whole ASCON context through MMIO?

H3 should be compared on context/session switching, not as a new raw ASCON datapath.

## Measured values

| Metric | Value |
| --- | ---: |
| Active crypto latency for one 8B context | 13 cycles |
| Active crypto throughput | 492.31 Mbps at 100 MHz |
| Firmware-visible `CONTEXT_SEL` interval | 36 cycles |
| RTL context bank select latency | 1 cycle |
| No-CRF reload lower-bound | 12 MMIO writes x 36 cycles = 432 cycles |
| Context-control speedup | 12.0x |

## Fair payload comparison

The fair table uses existing selective coherent DMA payload cycles and adds context overhead:

```text
H3 total cycles     = DMA fair cycles + 36
No-CRF total cycles = DMA fair cycles + 432
```

| Payload | DMA fair cycles | H3 + context select | H3 throughput | No-CRF reload lower-bound | No-CRF throughput | H3 speedup |
| ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 128B | 92 | 128 | 800.00 Mbps | 524 | 195.42 Mbps | 4.09x |
| 256B | 160 | 196 | 1044.90 Mbps | 592 | 345.95 Mbps | 3.02x |
| 512B | 312 | 348 | 1177.01 Mbps | 744 | 550.54 Mbps | 2.14x |
| 1024B | 584 | 620 | 1321.29 Mbps | 1016 | 806.30 Mbps | 1.64x |

## Green-cost proxy

Before FPGA/ASIC power analysis, use a transparent green-cost proxy:

```text
ControlGreenCost = context_cycles + 8 * mmio_writes + 4 * context_reload_events
```

For one session switch:

| Design | Context cycles | MMIO writes | Reload events | ControlGreenCost | Relative reduction |
| --- | ---: | ---: | ---: | ---: | ---: |
| No-CRF reload lower-bound | 432 | 12 | 1 | 532 | 1.00x |
| H3 multi-context | 36 | 1 | 0 | 44 | 12.09x lower |

For payload-level comparison:

| Payload | H3 total cycles | H3 green cost | No-CRF total cycles | No-CRF green cost | Green-cost speedup |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 128B | 128 | 136 | 524 | 624 | 4.59x |
| 256B | 196 | 204 | 592 | 692 | 3.39x |
| 512B | 348 | 356 | 744 | 844 | 2.37x |
| 1024B | 620 | 628 | 1016 | 1116 | 1.78x |

## What not to use as headline

Do not use these as the main throughput headline:

| Metric | Value | Reason |
| --- | ---: | --- |
| `test_dualcore_h3_context` cycles | 124220 | Includes boot, sync, verification, cache traffic |
| `test_dualcore_h3_benchmark` end-to-end | 7129 cycles / 1.80 Mbps | Diagnostic 2-context 8B flow, not bulk fair comparison |
| Active 8B core throughput | 492.31 Mbps | Useful sanity metric, but not the fair payload comparison |

## Competition-ready claim

For a smart-city edge gateway that alternates between secure sensor sessions, H3 reduces context-control cost from a no-CRF reload lower-bound of 432 cycles to a single 36-cycle context select. With the same DMA payload window, this gives 4.09x higher fair throughput at 128B packets and remains beneficial up to 1024B packets.

## Payload-size policy

The 128B-1024B rows are useful as latency-oriented packets, but they are too small to prove sustained DMA throughput. Fixed costs such as DMA start, cache snoop, output invalidation, status polling, and final tag write still dominate the short rows.

For the final competition benchmark, report two groups:

| Group | Payloads | Purpose |
| --- | --- | --- |
| Smart-city packet latency | 128B, 256B, 512B, 1024B | Shows gateway packet behavior |
| Sustained DMA throughput | 1536B, plus a DMA/core-only TB at 2KB/4KB/8KB | Shows amortized pipeline throughput |

The current full-SoC firmware places plaintext and ciphertext in DMEM at fixed addresses, so payloads above about 1.5KB should be measured with either a larger buffer map or a lighter ASCON-DMA testbench that bypasses full CPU boot.

## CPU comparison policy

Do not compare DMA throughput against a "CPU-direct" row without naming what the CPU is doing. In this project, CPU-direct usually means the CPU programs the ASCON hardware registers; it is still hardware crypto, not software ASCON.

Use three separate comparison columns:

| Column | Meaning |
| --- | --- |
| CPU software ASCON | Pure RISC-V software implementation; expected to be much slower |
| CPU-register-to-IP | CPU writes ASCON registers block by block; good small-packet baseline |
| DMA-to-IP | DMA streams memory payload into the ASCON IP; expected to win for larger payloads |

This keeps the comparison fair: DMA should be judged on memory-streaming and payload amortization, while CPU-register-to-IP is a control-path baseline.

## Current continuity finding

The ASCON core datapath can reach about 4.25Gbps at 100MHz in the direct core testbench, but the current DMA pump is not yet a fully continuous core-input stream. It packs two 64-bit RD FIFO beats into one 128-bit core block, asserts `core_data_valid`, then waits for `core_data_out_valid` before fetching the next block. This is correct and improves the old 64-bit feed, but it still leaves avoidable bubbles around the core.

Next RTL optimization target:

| Bottleneck | Current behavior | Target behavior |
| --- | --- | --- |
| DMA payload pump | Fetch 2 beats, present 1 block, wait for output | Prefetch next 128-bit block while core is in permutation |
| Input buffering | Single `payload_hi64` staging register | 2-entry 128-bit skid/ping-pong buffer |
| Test visibility | Throughput only | Add block gap, core-valid count, stall counters |
