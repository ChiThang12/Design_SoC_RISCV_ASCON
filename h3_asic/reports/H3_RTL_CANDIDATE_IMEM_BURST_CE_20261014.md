# H3 RTL candidate: IMEM burst-port clock-enable — 2026-10-14

## Hypothesis

The IMEM AXI/burst replica (`u_imem` read port 0) was instantiated with
`rd0_en_i=1'b1`, so its SRAM read port was enabled every cycle even while no
instruction-cache burst was active. Joules fixed-window hierarchy reports show
that IMEM contributes about `0.447 W` internal power, the largest non-leakage
block in the measurement. This candidate gates only that unused read port.

## RTL change

In `h3_core/rtl/inst_mem.v`:

```verilog
wire bram_read_en = burst_req || (burst_state == BURST_ACTIVE);
...
.rd0_en_i(bram_read_en)
```

CPU fetch uses the independent port 1 and remains controlled by `fetch_req`.
The first burst beat is covered by `burst_req`; all later beats are covered by
`BURST_ACTIVE`. No ASCON permutation, SRAM count, data width, protocol timing,
or clock-gating policy is changed.

## Pre-synthesis evidence

`bash h3_asic/scripts/run_asic_rtl_tests.sh` passed with
`ASIC_SRAM_MACRO` defined:

- IMEM macro burst protocol passed (`tb_inst_mem_macro`);
- SRAM wrapper, auth-stage SRAM, UART-boot and cache macro tests passed;
- full D-cache macro regression: `59 PASS / 0 FAIL`;
- behavioral and macro top-level elaboration passed.

## Required acceptance evidence

The candidate must still pass full functional packet/KAT regression and a
fresh macro Genus run using the baseline low-effort, one-CPU configuration.
Keep it only if macro counts are unchanged, setup/DRC remain acceptable, and
fixed-window Joules shows a meaningful reduction without throughput regression.
The new Genus entry point is `h3_asic/scripts/run_genus_imem_ce.tcl`.
