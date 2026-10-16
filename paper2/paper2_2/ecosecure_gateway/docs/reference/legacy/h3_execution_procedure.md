# H3 Execution Procedure

Tai lieu nay la quy trinh chay simulation truoc khi dua thiet ke len FPGA.

## 1. Chuan bi moi truong

Tu root repo:

```bash
cd "/home/windtc/Multi-Context ASCON Accelerator"
which iverilog
which vvp
```

Neu can build lai firmware:

```bash
cd "/home/windtc/Multi-Context ASCON Accelerator/gnu_toolchain"
./compile_c_to_hex.sh -i tests_dualcore/test_dualcore_h3_context.c -o tests_dualcore/test_dualcore_h3_context.hex -O 0
./compile_c_to_hex.sh -i tests_dualcore/test_dualcore_h3_benchmark.c -o tests_dualcore/test_dualcore_h3_benchmark.hex -O 0
```

## 2. Chay simulation H3

```bash
cd "/home/windtc/Multi-Context ASCON Accelerator"
bash paper2/paper2_2/ecosecure_gateway/scripts/run_h3_smartcity_sim.sh
```

Script se chay:

1. `test_dualcore_h3_context`
2. `test_dualcore_h3_benchmark`

Log duoc luu tai:

```text
paper2/paper2_2/ecosecure_gateway/sim_outputs/test_dualcore_h3_context.log
paper2/paper2_2/ecosecure_gateway/sim_outputs/test_dualcore_h3_benchmark.log
```

## 3. Doc ket qua

Functional proof can thay:

```text
[PASS] test_dualcore_h3_context
```

Benchmark proof can thay:

```text
[PASS] test_dualcore_h3_benchmark
h3_core_ops=2
avg_active_cycles=13.00
avg_mmio_interval_cycles=36.00
rtl_select_latency_cycles=1
```

## 4. Bang so sanh su dung cho bao cao

| Design point | Context switch overhead | MMIO writes | Claim |
| --- | ---: | ---: | --- |
| Single-context reload lower-bound | 432 cycles | 12 | Phai reload mode/key/nonce/plaintext/length |
| H3 multi-context | 36 cycles | 1 | Chi ghi `CONTEXT_SEL` |
| RTL bank select | 1 cycle | 0 | Datapath thay bank moi sau select |

## 5. Truoc khi len FPGA

Can co it nhat cac bang sau:

- Functional PASS log.
- Context-switch benchmark log.
- Fair throughput table theo payload.
- Energy proxy table.
- Register map delta.
- Slide mapping ung dung smart-city sensor gateway.
