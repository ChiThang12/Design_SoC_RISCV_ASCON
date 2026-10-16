# ASCON DMA Pipeline Throughput Review

Date: 2026-09-11

## Main conclusion

The current ASCON IP is improved toward high throughput, but the DMA-to-core input is not yet a fully continuous sustained stream.

The ASCON core itself can reach about 4.25 Gbps at 100 MHz in the direct core throughput testbench with 16-byte blocks. The remaining bottleneck is around the DMA payload pump and benchmark methodology, not the permutation datapath alone.

## Is data entering ASCON continuously?

Current behavior:

1. DMA read engine fills a 64-bit RD FIFO.
2. Payload pump stores the first 64-bit beat in `payload_hi64`.
3. Payload pump waits for the second 64-bit beat.
4. It presents one 128-bit block to ASCON core.
5. The FSM waits for `core_data_out_valid` before returning to fetch the next block.

This means the data path is pipelined at the memory/DMA level, but the core input is not yet an ideal continuous stream. There are control bubbles because the next 128-bit block is not prefetched while the core is doing the current block permutation.

## Why the old payload table is not enough

Payloads 128B, 256B, 512B, and 1024B are useful for smart-city packet latency, but they are small for proving sustained throughput. Fixed overheads still dominate:

- CPU register programming
- DMA start latency
- cache snoop read
- destination invalidate
- output tag write
- status polling

Therefore the final report should separate two benchmark groups:

| Benchmark group | Payloads | Purpose |
| --- | --- | --- |
| Packet latency | 128B, 256B, 512B, 1024B | Smart-city sensor packet behavior |
| Sustained throughput | 2KB, 4KB, 8KB or larger | Proves DMA/core pipeline efficiency |

The full-SoC sweep currently uses fixed DMEM buffers, so payloads beyond about 1.5KB are not convenient in that firmware path. For larger payloads, use a dedicated ASCON-DMA/core benchmark or extend the DMEM buffer map.

## CPU comparison correction

The old CPU-direct column should not be treated as pure CPU software throughput. In this SoC, CPU-direct usually means the CPU writes ASCON IP registers. That is still hardware acceleration through a register path.

Use three separate comparison baselines:

| Baseline | What it means | Expected result |
| --- | --- | --- |
| CPU software ASCON | RISC-V executes ASCON in C/assembly | Lowest throughput, highest cycles/byte |
| CPU-register-to-IP | CPU feeds ASCON IP block by block via MMIO | Good for tiny payloads, limited by MMIO |
| DMA-to-IP | DMA streams memory payload into ASCON IP | Best for medium/large payloads |

This prevents the paper from accidentally making CPU-direct look stronger than the DMA IP for the wrong reason.

## Next RTL optimization target

| Area | Current | Target |
| --- | --- | --- |
| Payload pump | Single 64-bit staging register | 2-entry 128-bit ping-pong buffer |
| Core input | Waits for output before fetching next block | Prefetch next block during permutation |
| RD FIFO | 64-bit entries | Keep 64-bit AXI but assemble 128-bit blocks early |
| WR FIFO | 64-bit entries | Already improved from 32-bit serialization |
| Counters | Throughput only | Add block-valid count, max valid gap, FIFO stall cycles |

## Test plan to make the result convincing

| Test | Metric | Why it matters |
| --- | --- | --- |
| Core-only 16B benchmark | Gbps, cycles/block | Shows upper bound of ASCON datapath |
| DMA/core-only benchmark | sustained Mbps for 2KB/4KB/8KB | Shows pipeline without CPU boot noise |
| Full-SoC packet sweep | 128B/256B/512B/1024B latency | Shows real smart-city packet behavior |
| CPU software ASCON | cycles/byte | Fair acceleration baseline |
| CPU-register-to-IP | MMIO cycles/block | Shows why DMA matters for large payloads |
| Correctness KAT | full ciphertext and tag | Prevents throughput-only weak claim |

## Recommended headline

Use this as the technical story:

A coherent ASCON DMA accelerator for smart-city edge gateways, optimized for multi-payload secure sensor streams. Small payloads demonstrate low packet latency and cache-coherent operation; large DMA/core benchmarks demonstrate sustained high throughput. The design separates CPU software, CPU-register-to-IP, and DMA-to-IP baselines for a fair green-computing comparison.
