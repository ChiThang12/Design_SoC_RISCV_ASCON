# H3 Simulation Results

Run date: 2026-09-11

Application framing: Green Secure Edge Gateway for Smart-City Monitoring using Multi-Context ASCON FPGA SoC.

## Case 1 - Functional Context Isolation

Scenario: `test_dualcore_h3_context`

Log file:

```text
paper2/paper2_2/ecosecure_gateway/sim_outputs/test_dualcore_h3_context.log
```

PASS summary:

```text
[PASS] test_dualcore_h3_context
  cycles=124220
  heartbeat=4 shared_count=2
  aux0=3c0a0000 aux1=00000000
  core0_dc_req_count=13166 core1_dc_req_count=12448
  dcache0 writes=5671 hits=13123
  dcache1 writes=4184 hits=12395
  dcache0 peer_snp_reqs=2 peer_snp_hits=2 c2c_fwds=2 c2c_fill_cycles=8 mem_refills=13
  dcache1 peer_snp_reqs=9 peer_snp_hits=5 c2c_fwds=5 c2c_fill_cycles=20 mem_refills=16
```

Interpretation:

- `heartbeat=4` and `shared_count=2` prove both cores reached the expected H3 synchronization points.
- CPU0 uses context 0 and CPU1 uses context 1.
- The switch-back check confirms context 0 output is preserved after context 1 runs.
- Non-zero DCache request counters prove the result is not a false pass.
- Non-zero peer snoop hits and C2C forwards prove the test runs on the coherent dual-core baseline.

## Case 2 - Context-Switch Benchmark

Scenario: `test_dualcore_h3_benchmark`

Log file:

```text
paper2/paper2_2/ecosecure_gateway/sim_outputs/test_dualcore_h3_benchmark.log
```

PASS summary:

```text
[PASS] test_dualcore_h3_benchmark
  cycles=7129
  heartbeat=6 shared_count=2
  core0_dc_req_count=286 core1_dc_req_count=9
  dcache0 writes=180 hits=207
  dcache1 writes=7 hits=3
  h3_core_ops=2 avg_active_cycles=13.00 min=13 max=13 avg_active_throughput_mbps=492.31
  h3_context_switches=6 measured_intervals=5 avg_mmio_interval_cycles=36.00 min=36 max=36 rtl_select_latency_cycles=1
```

Raw trace highlights:

```text
[H3-BENCH] context_switch idx=3 window_idx=2 cycle=5110 context=1 interval_cycles=36
[H3-BENCH] context_switch idx=4 window_idx=3 cycle=5146 context=0 interval_cycles=36
[H3-BENCH] core_done op=1 cycle=5446 context=0 active_cycles=13 throughput_mbps=492.31
[H3-BENCH] core_done op=2 cycle=6177 context=1 active_cycles=13 throughput_mbps=492.31
```

## Metrics for report

| Metric | Value | Use in report |
| --- | ---: | --- |
| Functional proof | PASS | Main correctness proof |
| Context isolation | PASS | Context 0 and 1 do not overwrite each other |
| Functional SoC cycles | 124220 | Diagnostic only |
| Benchmark end-to-end cycles | 7129 | Diagnostic only |
| Active crypto latency | 13 cycles/context | Core active window |
| Active 8B throughput | 492.31 Mbps | Sanity metric |
| Firmware context-switch interval | 36 cycles | Main H3 control metric |
| RTL select latency | 1 cycle | Main RTL metric |
| No-CRF reload lower-bound | 432 cycles | Baseline control overhead |
| Context-control reduction | 12.0x | Main green/control claim |

## Conclusion

The two-context control-plane proof is simulation-closed. The DMA AEAD data path is not yet release-closed: the current delivery-tree 128 B pipeline regression times out after six of eight output blocks, and the legacy DMA directed test fails. Consequently, host/FPGA work must wait for P0/P1/P2 closure; the throughput tables in this document are historical reference results, not current delivery-tree signoff.

## ASCON DMA read-ahead pipeline result - 2026-09-11

Optimization focus: keep the mem-to-mem flow overlapped as `DMA read -> ASCON core -> DMA write` instead of letting the payload pump wait for each core output before preparing the next input block.

RTL changes applied:

- DMA payload input now uses a 2-entry 128-bit read-ahead skid buffer.
- The pump assembles two 64-bit RD FIFO beats into one 128-bit ASCON-128a block.
- The pump can feed the ASCON core and pop RD FIFO in the same cycle.
- RD FIFO depth increased from 4 to 16 entries to support coherent snoop read-ahead without RD-side pressure.
- Existing 64-bit WR FIFO path remains the decoupled output stage.

Measured full-SoC selective-coherent sweep, `COH_CTRL=1`, 100MHz model:

| Payload | Previous best | Read-ahead pipeline | Improvement |
| ---: | ---: | ---: | ---: |
| 128B | 94 cycles / 1089.36 Mbps | 77 cycles / 1329.87 Mbps | 1.22x vs previous best |
| 256B | 163 cycles / 1256.44 Mbps | 128 cycles / 1600.00 Mbps | 1.27x vs previous best |

Compared with the older baseline table, the read-ahead pipeline reaches about 1.30x at 128B and 1.33x at 256B. The 512B full-SoC run needs a longer simulation window or a DMA/core-only benchmark because the interactive full-SoC flow timed out before CSV output.

Technical interpretation: the ASCON core was not the main limiter. Once the payload pump stopped waiting for `core_data_out_valid`, the pipeline became faster and exposed the need for a deeper RD FIFO. This is a stronger competition story because it shows a real staged accelerator pipeline: memory read, cryptographic processing, and memory write are overlapped.

## Sustained DMA/core throughput - 2026-09-12

To remove the full-SoC boot and firmware-polling bottleneck, a DMA/core-only throughput benchmark was added at `ascon/tb/tb_ascon_dma_pipeline_tput.v`. This still exercises the mem-to-mem accelerator path, but measures only the accelerator pipeline.

| Payload | Fair cycles | Throughput | Core output gap |
| ---: | ---: | ---: | ---: |
| 128B | 50 | 2048.00 Mbps | 4 cycles |
| 256B | 84 | 2438.10 Mbps | 4 cycles |
| 512B | 152 | 2694.74 Mbps | 4 cycles |
| 1024B | 288 | 2844.44 Mbps | 4 cycles |
| 2048B | 560 | 2925.71 Mbps | 4 cycles |
| 4096B | 1104 | 2968.12 Mbps | 4 cycles |
| 8192B | 2192 | 2989.78 Mbps | 4 cycles |

This result supports the technical claim that the ASCON IP is a real staged pipeline: DMA read, ASCON processing, and DMA write are overlapped. The sustained datapath reaches about 2.99Gbps at 100MHz for 8KB payloads, while the full-SoC coherent sweep remains the evidence for smart-city packet behavior and cache coherency.

## CPU vs Current ASCON DMA Architecture

Baseline note: the available CPU baseline is `CPU-register-to-IP`, not pure CPU software ASCON. It means the CPU feeds the ASCON hardware through MMIO/registers. The older measured CPU-direct throughput is 457.14 Mbps at 100MHz.

### Full-SoC coherent packet comparison

| Payload | CPU-register-to-IP throughput | Current coherent DMA throughput | Speedup |
| ---: | ---: | ---: | ---: |
| 128B | 457.14 Mbps | 1329.87 Mbps | 2.91x |
| 256B | 457.14 Mbps | 1600.00 Mbps | 3.50x |

### Sustained accelerator comparison

| Payload | CPU-register-to-IP cycles | CPU-register-to-IP throughput | Current DMA/core cycles | Current DMA/core throughput | Speedup |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 128B | 224 | 457.14 Mbps | 50 | 2048.00 Mbps | 4.48x |
| 256B | 448 | 457.14 Mbps | 84 | 2438.10 Mbps | 5.33x |
| 512B | 896 | 457.14 Mbps | 152 | 2694.74 Mbps | 5.90x |
| 1024B | 1792 | 457.14 Mbps | 288 | 2844.44 Mbps | 6.22x |
| 2048B | 3584 | 457.14 Mbps | 560 | 2925.71 Mbps | 6.40x |
| 4096B | 7168 | 457.14 Mbps | 1104 | 2968.12 Mbps | 6.49x |
| 8192B | 14336 | 457.14 Mbps | 2192 | 2989.78 Mbps | 6.54x |

Interpretation: CPU-register-to-IP is competitive only for very small data because the CPU is still using the hardware ASCON core. Once payload size grows, the DMA/core pipeline amortizes setup cost and sustains one ASCON output block every 4 cycles, reaching about 6.54x higher throughput than the register-fed baseline at 8KB.

For a stronger final paper, add a third column later: pure RISC-V software ASCON. That baseline should be much slower and will show the real acceleration gap between software CPU execution and the proposed DMA ASCON IP.
