# H3 RTL Closure Checklist

Updated: 2026-09-12

Application target:

**Green Secure Edge Gateway for Smart-City Monitoring using Multi-Context ASCON FPGA SoC**

## Closure status

H3 is closed enough for the pre-FPGA simulation phase if the goal is:

- add `CONTEXT_SEL` and a 2-context CRF to the ASCON register interface
- prove context isolation on a dual-core coherent SoC
- measure context-switch overhead
- report fair multi-session throughput using `DMA fair cycles + context overhead`
- package the result as a smart-city secure gateway workload

## Completed items

| Item | Status | Evidence |
| --- | --- | --- |
| `CONTEXT_SEL` register | Done | Offset `0x008` |
| 2 context banks | Done | mode, length, key, nonce, plaintext, ciphertext, tag, AD metadata |
| Active-context latch | Done | context latched at `core_start` / `dma_start` |
| Firmware helper | Done | `ascon_select_context(context_id)` |
| Dual-core functional proof | PASS | `test_dualcore_h3_context` |
| Context-switch benchmark | PASS | `test_dualcore_h3_benchmark` |
| Active-context stability trace | PASS | `sim_outputs/test_dualcore_h3_benchmark_active.log`: 2 operations, 0 context mismatches |
| Re-runnable simulation script | Done | `scripts/run_h3_smartcity_sim.sh` |
| Simulation logs | Done | `sim_outputs/*.log` |
| Fair comparison table | Done | `h3_benchmark.md`, `../../../results/h3_fair_comparison.csv` |
| Green-cost proxy | Done | `../../../results/h3_energy_proxy.csv`, `h3_benchmark.md` |
| Smart-city application framing | Done | `../../../README.md`, `smartcity_simulation_plan.md` |

## Current paper/demo metrics

| Metric | Value |
| --- | ---: |
| Functional proof | PASS |
| H3 MMIO context switch | 36 cycles |
| RTL context select | 1 cycle |
| Reload lower-bound without CRF | 432 cycles |
| Control overhead reduction | 12.0x |
| H3 128B fair multi-context | 128 cycles / 800.00 Mbps |
| No-CRF 128B lower-bound | 524 cycles / 195.42 Mbps |
| H3 128B fair speedup | 4.09x |
| H3 control green-cost proxy | 44 |
| No-CRF control green-cost proxy | 532 |
| Green-cost reduction | 12.09x |

## Important claims and limits

1. H3 does not accelerate the ASCON datapath itself.

It reduces the cost of switching secure sessions for multi-sensor workloads.

2. H3 is not yet a multi-tenant DMA scheduler.

The DMA receives/latches `context_id`, but the current claim is CRF/context-bank support, not parallel DMA scheduling.

3. Current prototype has 2 contexts.

This is enough for proof. A 4-context version would make the smart-city story stronger.

4. Energy result is a proxy.

The current result is a cycle/MMIO based green-cost proxy. FPGA board power or ASIC power estimation can be added later.

## Release-Blocking Work Remaining

The following work is not complete. Do not claim a standards-complete or
production-ready ASCON IP until every P0 item is PASS and each P1 item has
its listed directed regression.

| Priority | Area | Work remaining | Current evidence / risk | Exit criterion |
| ---: | --- | --- | --- | --- |
| P0 | AXI slave | Close AXI4-Full protocol and error regression. | Delivery-tree regression passes 161 checks, including W-before-AW, backpressure, alignment/size/burst errors, early/late `WLAST`, and reset-mid-transaction. | PASS. |
| P0 | AEAD KAT | Add NIST encrypt and decrypt KAT matrix. | `tb_ascon_core_nist_boundary.v` passes 74 checks for all AD/message lengths `0,1,15,16,17,32`, plus tag/ciphertext tamper rejection. | Retain vector generator and regression log; add external NIST CAVP corpus before release. |
| P0 | AD DMA | Verify the 128-bit AD assembler end-to-end. | `tb_pic_encrypt.v` passes 24 encrypt/decrypt checks for AD lengths `0,1,15,16,17,32` and 64-byte payload/tag goldens. | PASS. |
| P0 | CPU-direct | Add full 128-bit firmware/SoC regression and define length limit. | 48 independent firmware KATs pass: encrypt, decrypt, and tampered-tag rejection for each length 1-16 B. CPU-direct accepts one block only (0-16 B); larger payloads use DMA. | PASS. |
| P1 | DMA robustness | Re-run sustained range and inject failures. | Payload pipeline passes 128/256/512 B only. | 1 KiB+ selected regression, read/write `RESP` errors, FIFO full/underflow, timeout and unaligned-address behavior all pass. |
| P1 | Security | Test zeroize and key protection at register level. | `test_ascon_zeroize` passes on full SoC; AXI regression proves ZEROIZE aborts active core/DMA and scrubs pending unauthenticated decrypt data. | PASS at IP/SoC regression scope. |
| P1 | SoC integration | Run firmware regressions for CPU 128-bit, DMA AD, decrypt mismatch, IRQ and watchdog. | Single-hart `test_ascon_cpu8_noad` now reports PASS; `run_soc_ascon.v` disables CPU1 for per-firmware regressions, avoiding duplicate MMIO/UART traffic. | Each firmware test returns PASS on `tb_soc`; active context remains stable while operation is in flight. |
| P2 | Verification quality | Add assertions and coverage. | No maintained coverage summary. | Handshake/FIFO/context assertions enabled; coverage or a documented directed-test matrix is retained. |
| P2 | FPGA implementation | Add board target, constraints and synthesis/P&R flow. | `iverilog`/`verilator` are available; no Yosys/vendor P&R tool or XDC/SDC/PCF target was found. | Target part, clock constraints, Fmax, LUT/FF/BRAM, timing report and board result are archived. |
| P2 | Product/demo | UART/USB host protocol and dashboard workload. | Not implemented. | Reproducible host-to-FPGA secure-gateway demonstration. |

## Recommended next work before FPGA demo

| Priority | Task | Reason |
| ---: | --- | --- |
| P1 | Add UART/USB command protocol spec | Needed for laptop-host interaction |
| P1 | Add host dashboard workload generator | Turns RTL into a visible smart-city demo |
| P1 | Add MMIO readback test for banked registers | Stronger register-level isolation proof |
| P0 | Run AD-DMA KAT matrix after 128-bit assembler change | RTL implementation exists but has no end-to-end KAT evidence |
| P1 | Add NIST AEAD128 KATs, AD length sweep, and decrypt/tag-mismatch tests | Required before a standards-compliant AEAD claim |
| P2 | Close AXI directed error/backpressure regressions and key-read policy tests | Required before an integration/security claim |
| P2 | Add DMA `context_id_active` smoke test | Strengthens DMA-side claim |
| P2 | Add idle/clock-enable counters | Stronger green-IC story |
| P2 | Extend from 2 contexts to 4 contexts | Better mapping to multi-sensor gateway |
| P3 | Add FPGA UART integration | Final live demo path |

## Closure conclusion

H3 context banking is simulation-proven for the two-context benchmark, but the
full ASCON IP is not release-closed. AXI contract closure, AEAD boundary KATs,
AD-DMA verification, security regressions and FPGA implementation evidence are
required before FPGA integration or standards-complete claims.
