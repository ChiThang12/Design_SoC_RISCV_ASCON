# H3 250-MHz Branch-Compare v7 Pre-Genus Review

Date: 2026-10-16 ICT

## Purpose

V6 closed the ATU-to-AXI address path, but its 4.000-ns Genus run left only
`+37.3 ps` WNS. The new worst path starts at CPU WB forwarding, passes through
the general ALU operand selection and unsigned branch comparison, and ends at
the IFU PC redirect. V7 isolates only that path before requesting another
expensive synthesis run.

## RTL change

In `h3_core/rtl/riscv_cpu_core_v2.v`, branch equality, signed less-than and
unsigned less-than now compare the already-forwarded `rs1` and `rs2` operands
directly. Branch decisions no longer pass through ALU operand selectors for
immediates, LUI/AUIPC and WB result classes. Pipeline depth, branch encoding,
target generation, redirect, flush and architectural latency are unchanged.

The ALU comparison outputs are intentionally unconnected. Because they have
no remaining fanout, synthesis can remove the old comparison cones instead of
retaining duplicate comparators. V7 does not add architectural clock gating or
a new clock domain.

## Pre-Genus gates

| Gate | Result | Evidence |
| --- | --- | --- |
| Whole-SoC Verilator lint | PASS | Exit code 0; no new latch, multi-driver, width error or combinational-loop finding. Existing project warnings remain tracked separately. |
| Directed branch simulation | PASS | 13/13 cases at a 250-MHz test clock: BEQ/BNE/BLT/BGE/BLTU/BGEU taken/not-taken with WB/MEM forwarding, plus a load-use stall followed by WB forwarding. |
| Server Xcelium directed test | PASS | `h3_asic/work/xrun_branch_compare_v7/xrun.log`. |
| 250-MHz firmware DMA | PASS | 1-KiB encrypt/decrypt/tamper; active window remains 1,158 cycles. |
| Power activity artifact | PASS | `h3_asic/work/xrun_250mhz_branch_compare_v7/h3_dma_active_1024_250mhz_branch_compare_v7.power.vcd`. Window `#1833342000` to `#1837978000`. |
| Consolidated server regression | PASS, 15/15 | `h3_asic/work/xrun_pre_cdc_20261016_183959/RUN_SUMMARY.txt`; standalone AON/reset/ICG remains 68/68. |
| Server source integrity | PASS | SHA-256 checksums match the local canonical RTL, testbench and scripts after upload. |

## Potential-failure audit

- Signed and unsigned comparisons are separate and tested with `-1` versus
  `+1`, so sign interpretation cannot silently alias.
- Both taken and not-taken forms of every RV32I conditional branch are tested.
- Taken branches prove fall-through poison instructions are flushed.
- MEM and WB forwarding are exercised on every arithmetic directed case,
  matching the v6 critical-path startpoint. A separate LW-to-BEQ case proves
  the load-use stall and subsequent WB forwarding path.
- JAL/JALR and fetch-stall regressions remain passing, protecting redirect and
  pipeline-control behavior outside conditional branches.
- DMA, ASCON KAT/boundaries, WFI/power control, SRAM macro behavior and the
  prior multiplier/ATU candidates remain passing.
- Comparator inputs are not operand-isolated in v7. This avoids inserting a
  timing mux on the target path; dynamic-power impact must be measured only if
  Genus passes the timing-margin gate.
- The active top is still single-clock. The standalone AON/ICG PASS is not CDC
  closure and v7 must not be described as a multi-domain implementation.

## Synthesis contract and acceptance

Run only:

```csh
genus -f h3_asic/scripts/run_genus_250mhz_branch_compare_v7.tcl
```

The script retains one CPU, low effort, SRAM macros enabled, inferred global
clock gating disabled and the existing 4.000-ns SDC. Accept v7 for further
power/PD work only if all of the following hold:

- normal Genus exit, no unresolved or empty modules;
- TNS `0` and WNS at least `+0.300 ns`;
- 72 SRAM instances and 32 explicit SRAM-port ICGs remain intact;
- transition/capacitance/fanout do not regress materially from v6
  (`257/552/207`);
- the critical path and area report confirm that the old ALU compare cone was
  removed rather than duplicated.

If WNS remains below `+0.300 ns`, keep the 200-MHz run as the PD master and do
not spend a Joules run on v7. If the gate passes, use the already generated v7
VCD for matched Joules analysis before selecting it for Innovus.
