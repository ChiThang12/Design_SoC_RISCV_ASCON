# H3 Source-Tree Pre-FPGA Simulation Results

Run scope: self-contained H3 package under:

```text
paper2/paper2_2/ecosecure_gateway/src
```

Run command:

```bash
bash paper2/paper2_2/ecosecure_gateway/scripts/run_h3_src_pre_fpga_sim.sh
```

Log directory:

```text
paper2/paper2_2/ecosecure_gateway/sim_outputs/h3_src_pre_fpga
```

## Summary

### Self-Contained H3 Source Tree

| Case | Evidence | Result |
| --- | --- | --- |
| `soc_top_elab` | `iverilog -s soc_top` exits cleanly | PASS |
| `nist_core_no_ad` | `[PASS] NIST Ascon-AEAD128 smoke` | PASS |
| `nist_core_ad16` | `[PASS] NIST Ascon-AEAD128 smoke` | PASS |
| `nist_core_boundary` | `74 PASS, 0 FAIL` | PASS |
| `axi_slave` | `161 PASS, 0 FAIL` | PASS |
| `dma_directed` | `76 PASS, 0 FAIL` | PASS |
| `dma_ad_e2e` | `pass=24 fail=0` | PASS |
| `dma_stress_128b_to_8k` | `7 PASS, 0 FAIL` | PASS |

### Smart-City / Dual-Core H3 Evidence

Run command:

```bash
bash paper2/paper2_2/ecosecure_gateway/scripts/run_h3_smartcity_sim.sh
```

| Case | Evidence | Result |
| --- | --- | --- |
| `test_dualcore_h3_context` | `heartbeat=4`, both cores active, context 0/1 independent, C2C counters nonzero | PASS |
| `test_dualcore_h3_benchmark` | `avg_mmio_interval_cycles=36.00`, `rtl_select_latency_cycles=1`, active cycles `13` | PASS |

## Key Fixes Made To The H3 Package

These were package/compile fixes needed for the H3 source tree to stand alone:

- added missing `src/memory/inst_mem.v`
- added missing `src/memory/data_mem_burst.v`
- fixed UART include path in `src/peripherals/uart/uart_top.v`
- removed a duplicate `cpu1_dcache_req` redeclaration in `src/soc_top.v`

## Throughput Evidence From H3 Source Tree

The sustained DMA/core stress test reports:

| Payload | Fair cycles | Throughput |
| ---: | ---: | ---: |
| 128 B | 51 | 2007.84 Mbps |
| 256 B | 84 | 2438.10 Mbps |
| 512 B | 152 | 2694.74 Mbps |
| 1024 B | 288 | 2844.44 Mbps |
| 2048 B | 560 | 2925.71 Mbps |
| 4096 B | 1104 | 2968.12 Mbps |
| 8192 B | 2192 | 2989.78 Mbps |

Note: these are RTL simulation results, not FPGA board measurements.

## Vivado Re-Simulation Bundle

The source/testbench/vector bundle for Vivado re-simulation is at:

```text
paper2/paper2_2/ecosecure_gateway/fpga/vivado_sim_bundle
```

It includes a copied `src/` tree and reference logs from this run.

## Remaining Before FPGA Board Bring-Up

This pass closes source-tree simulation packaging for ASCON IP and H3 SoC
elaboration. It does not yet prove board boot or UART firmware execution.

Next required milestone:

```text
PYNQ-Z2 bitstream + H3 SoC + UART HELLO/PASS
```
