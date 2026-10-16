# ASCON DMA High-Throughput Optimization Notes

Date: 2026-09-11

Goal: raise sustained ASCON DMA throughput before FPGA by removing avoidable packing/serialization overhead around a core that already reaches about 4.25 Gbps at 100 MHz in CPU-direct 16B/block mode.

## Finding

The ASCON datapath already consumes a 128-bit data block internally. The DMA path, however, was still shaped like an 8B/block stream:

- payload pump provided only two 32-bit words and zero-filled the lower 64 bits at top level
- write FIFO used 32-bit entries, so one 128-bit ciphertext block needed four FIFO push cycles
- firmware sweep configured `DATA_LEN=8`, which matched the old 8B DMA path but not the 128-bit datapath capability

## RTL Changes

| Area | Change | Purpose |
| --- | --- | --- |
| DMA payload pump | Packs two 64-bit RD FIFO beats into one 128-bit core block | Halves core block/permutation count for 16B-aligned DMA payloads |
| ASCON top mux | Passes four DMA plaintext words into `core_data_in_mux` instead of zero-padding lower 64 bits | Uses full 128-bit datapath |
| ASCON top data length | Uses `data_len=16` in DMA mode | Makes datapath treat the full 128-bit block as valid data |
| DMA result path | Adds `core_ctext_2/3` from core output to DMA | Preserves full 128-bit ciphertext |
| WR FIFO | Changes from 32-bit entries to 64-bit AXI-beat entries | Cuts ciphertext/tag enqueue cycles in half |
| DMA write engine | Consumes one 64-bit FIFO entry per AXI write beat | Removes internal 32-to-64 serializer bottleneck |

## Fast Regression Results

Mode: selective coherent DMA, `COH_CTRL=1`, fair metric = `DMA_START -> last M2_B`, clock = 100 MHz.

| Payload | Before cycles | Before throughput | After cycles | After throughput | Gain |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 128B | 100 | 1024.00 Mbps | 94 | 1089.36 Mbps | 1.064x |
| 256B | 170 | 1204.71 Mbps | 163 | 1256.44 Mbps | 1.043x |

The improvement is modest on small payloads because fixed SoC/coherency/startup overhead dominates. The technical value is still important: the DMA path now matches the 128-bit ASCON datapath instead of forcing a 64-bit legacy feed.

## Verified Regressions

- `ascon/tb/tb_core_tput.v` still reports 4.25 Gbps peak core throughput at 100 MHz.
- `test_dualcore_h3_context` PASS.
- `test_dualcore_h3_benchmark` PASS.

## Long Simulations Still Needed

512B and 1024B full-SoC sweeps are slow in Icarus/WSL and timed out in the short interactive run. They should be run as long jobs before final numbers are frozen:

```bash
cd /home/windtc/Design_SoC_RISCV_ASCON
COH_CTRL=1 bash run_coherent_sweep.sh 512 1024
```

Expected direction: larger payloads should benefit more from the 128-bit block packing and 64-bit write FIFO because fixed setup overhead is amortized.

## Next High-Impact Optimizations

1. Add stall counters: RD FIFO empty, WR FIFO full, core waiting for input, AXI read wait, AXI write wait.
2. Sweep `RD_FIFO_DEPTH` and `WR_FIFO_DEPTH` to find the best FPGA setting.
3. Add a dedicated lightweight ASCON-DMA throughput testbench that avoids full SoC boot time.
4. Add KAT/ciphertext verification for the new 128-bit DMA packing path, not only non-zero output checks.
5. Run synthesis for `G_SBOX_PIPELINE=0` vs `G_SBOX_PIPELINE=1` and compare Fmax, LUT/FF, and Mbps/LUT.

## 2026-09-11 read-ahead pipeline update

The DMA payload pump has been changed from a wait-for-output loop into a 128-bit read-ahead pipeline:

- RD engine fills a deeper 16-entry 64-bit RD FIFO.
- Payload pump assembles two 64-bit beats into one 128-bit ASCON block.
- A two-entry 128-bit skid buffer keeps upcoming blocks ready while the ASCON core is busy.
- The pump can feed the ASCON core and pop the RD FIFO in the same cycle.
- WR path remains decoupled through the 64-bit WR FIFO.

Measured selective-coherent full-SoC sweep, `COH_CTRL=1`, 100MHz model:

| Payload | Before optimization | DMA128/WR64 | Read-ahead RD16 | Gain vs before |
| ---: | ---: | ---: | ---: | ---: |
| 128B | 100 cycles / 1024.00 Mbps | 94 cycles / 1089.36 Mbps | 77 cycles / 1329.87 Mbps | 1.299x |
| 256B | 170 cycles / 1204.71 Mbps | 163 cycles / 1256.44 Mbps | 128 cycles / 1600.00 Mbps | 1.328x |

The first read-ahead attempt exposed a real pipeline bottleneck: the original 4-entry RD FIFO was too shallow for coherent snoop read-ahead, causing RD-side pressure at 256B. Increasing RD FIFO depth to 16 lets the read, core, and write stages overlap cleanly for the measured payloads.

512B and above should be measured as long simulations or with a lighter DMA/core-only benchmark, because the full-SoC boot-and-firmware path timed out in the interactive run.

## 2026-09-12 DMA/core-only sustained benchmark

The previous full-SoC benchmark was limited by CPU boot, firmware polling, and small DMEM buffers. To isolate the accelerator pipeline, a new DMA/core-only testbench was added:

- Testbench: `ascon/tb/tb_ascon_dma_pipeline_tput.v`
- Path measured: AXI memory model -> DMA read -> RD FIFO -> 128-bit ASCON input skid -> ASCON core -> WR FIFO -> AXI memory model
- CPU boot and firmware polling are removed from the timing window.
- Default high-throughput configuration uses `RD_FIFO_DEPTH=512` and `WR_FIFO_DEPTH=1024`; the IP defaults were raised to this deep-buffer configuration for sustained read-ahead and output decoupling.

Measured at 100MHz model:

| Payload | Fair cycles | Throughput | Core output blocks | Avg core output gap | Max gap |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 128B | 50 | 2048.00 Mbps | 8 | 4.00 cycles | 4 |
| 256B | 84 | 2438.10 Mbps | 16 | 4.00 cycles | 4 |
| 512B | 152 | 2694.74 Mbps | 32 | 4.00 cycles | 4 |
| 1024B | 288 | 2844.44 Mbps | 64 | 4.00 cycles | 4 |
| 2048B | 560 | 2925.71 Mbps | 128 | 4.00 cycles | 4 |
| 4096B | 1104 | 2968.12 Mbps | 256 | 4.00 cycles | 4 |
| 8192B | 2192 | 2989.78 Mbps | 512 | 4.00 cycles | 4 |

Interpretation: after the payload pump was changed to valid-hold plus read-ahead buffering, the ASCON core produces one output block every 4 cycles in the sustained region. Throughput approaches 3.0Gbps at 100MHz for large payloads. This is the correct headline for the accelerator datapath; the full-SoC packet sweep remains the system-level latency/coherency proof.

Recommended reporting split:

| Evidence | Use in paper/demo |
| --- | --- |
| Full-SoC coherent sweep 128B/256B | Real packet latency, cache-coherent smart-city gateway behavior |
| DMA/core-only 128B-8192B | Sustained accelerator throughput and pipeline efficiency |
| CPU software ASCON | True CPU-only acceleration baseline |
| CPU-register-to-IP | Register-path hardware baseline for small packets |

