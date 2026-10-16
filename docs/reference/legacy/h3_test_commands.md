# H3 Simulation Commands

This file contains the canonical simulation flow for the smart-city H3 package.

## Run all H3 simulation cases

From the root repo:

```bash
cd /home/windtc/Design_SoC_RISCV_ASCON
bash paper2/paper2_2/ecosecure_gateway/scripts/run_h3_smartcity_sim.sh
```

The script elaborates and runs:

1. `test_dualcore_h3_context`
2. `test_dualcore_h3_benchmark`

Generated logs:

```text
paper2/paper2_2/ecosecure_gateway/sim_outputs/test_dualcore_h3_context.log
paper2/paper2_2/ecosecure_gateway/sim_outputs/test_dualcore_h3_benchmark.log
```

## Optional: rebuild firmware hex

```bash
cd /home/windtc/Design_SoC_RISCV_ASCON/gnu_toolchain
./compile_c_to_hex.sh -i tests_dualcore/test_dualcore_h3_context.c -o tests_dualcore/test_dualcore_h3_context.hex -O 0
./compile_c_to_hex.sh -i tests_dualcore/test_dualcore_h3_benchmark.c -o tests_dualcore/test_dualcore_h3_benchmark.hex -O 0
```

## Expected PASS markers

Functional isolation:

```text
[PASS] test_dualcore_h3_context
```

Context-switch benchmark:

```text
[PASS] test_dualcore_h3_benchmark
h3_core_ops=2 avg_active_cycles=13.00 min=13 max=13 avg_active_throughput_mbps=492.31
h3_context_switches=6 measured_intervals=5 avg_mmio_interval_cycles=36.00 min=36 max=36 rtl_select_latency_cycles=1
```

## Manual elaboration reference

Functional test:

```bash
iverilog -g2005 -I. \
  -DTEST_HEX='"gnu_toolchain/tests_dualcore/test_dualcore_h3_context.hex"' \
  -DSCENARIO_NAME='"test_dualcore_h3_context"' \
  -DEXPECT_SIG0="32'h3C000001" \
  -DEXPECT_SIG1="32'h3C000002" \
  -DHEARTBEAT_MIN=4 \
  -DDC_REQ_MIN=12 \
  -DTIMEOUT_CYCLES=500000 \
  -o /tmp/test_dualcore_h3_context.out \
  tb_soc/tb_soc_dualcore_suite.v
vvp /tmp/test_dualcore_h3_context.out
```

Benchmark test:

```bash
iverilog -g2005 -I. \
  -DH3_BENCH_TRACE \
  -DTEST_HEX='"gnu_toolchain/tests_dualcore/test_dualcore_h3_benchmark.hex"' \
  -DSCENARIO_NAME='"test_dualcore_h3_benchmark"' \
  -DEXPECT_SIG0="32'h3C00B001" \
  -DEXPECT_SIG1="32'h3C00B002" \
  -DHEARTBEAT_MIN=6 \
  -DDC_REQ_MIN=0 \
  -DTIMEOUT_CYCLES=500000 \
  -o /tmp/test_dualcore_h3_benchmark.out \
  tb_soc/tb_soc_dualcore_suite.v
vvp /tmp/test_dualcore_h3_benchmark.out
```
