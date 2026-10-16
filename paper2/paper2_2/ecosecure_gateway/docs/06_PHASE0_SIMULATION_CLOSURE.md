# Phase 0 Simulation Closure

This document is the authoritative simulation gate for the current
single-CPU H3 EcoSecure FPGA demo. It supersedes older dual-core/MESI demo
material in this directory for board bring-up decisions.

## Reproduce

Run from the H3 root:

```bash
bash h3_core/scripts/run_phase0_regression.sh
```

The full stress test can take longer than the short functional tests under
Icarus because it models an 8 KiB DMA transfer cycle by cycle.

## Verified RTL Evidence

| Target | Testbench | Result | What it proves |
| --- | --- | --- | --- |
| Firmware BRAM boot and UART wake-up | `tb_h3_firmware_hello`, `tb_h3_firmware_kat` | PASS | BRAM image boots and emits `HELLO KAT PASS`. |
| UART secure packet control plane | `tb_h3_firmware_uart_packet` | PASS | CRC reject, context 0/1 selection, encrypt, tampered decrypt, ECO/PERF, metrics, and counter clear. |
| AEAD NIST boundary lengths | `tb_ascon_core_nist_boundary` | 74 PASS, 0 FAIL | AD/message lengths 0, 1, 15, 16, 17, and 32 bytes; encrypt/decrypt plus tampered tag and ciphertext. |
| DMA protocol and fail-closed behavior | `tb_ascon_dma` | 76 PASS, 0 FAIL | AXI errors/backpressure, context latch, coherent read path, authenticated-only plaintext writes. |
| Sustained DMA payloads | `tb_ascon_dma_pipeline_tput` | 7 PASS, 0 FAIL | 128 B through 8 KiB, core output count, write beat count, no FIFO overflow, output gap at most 4 cycles. |
| Firmware UART/DMA long frames | `tb_h3_firmware_dma_packet` | PASS at 1 KiB/8 KiB | UART framing, DMEM staging, DMA encrypt/decrypt, CRC, and fail-closed tampered decrypt. |
| CPU/control integration | CPU call/return tests, power manager, SoC-control test, `h3_soc_top` elaboration | PASS | CPU fetch/interrupt path, WFI policy controls, and canonical top elaboration. |

The DMA stress measurements at the 10 ns simulated clock are RTL-model
measurements, not FPGA measurements. The observed 1 KiB result is 288 fair
cycles / 2.844 Gbps and the 8 KiB result is 2,192 fair cycles / 2.990 Gbps.
They must be reported as *post-simulation throughput* until Phase 1 timing
closure proves a 100 MHz implementation.

The long-frame firmware test is run separately because UART-timed 8 KiB
traffic is intentionally much longer than the Phase 0 suite. It is closed in
simulation only and does not provide a board throughput claim.

## Simulation Gate Decision

The required Phase 0 simulation targets are closed for the RTL components:
NIST correctness and boundaries, two-context control, fail-closed path, UART
firmware control plane, ECO/PERF counters, and DMA stress at 1 KiB/8 KiB.

`Phase 2B` is closed in simulation: firmware stages 1 KiB and 8 KiB UART
frames in DMEM, invokes DMA, returns the output, and verifies encrypt, valid
decrypt, plus fail-closed tampered decrypt end-to-end. Its concrete
firmware/linker and remaining board gate are in
`docs/07_PHASE2B_DMA_FIRMWARE_GATE.md`.

## Must Be Run On The PYNQ-Z2

These gates cannot be closed by RTL simulation and are deliberately left for
the FPGA procedure:

1. Run Vivado synthesis and implementation at 50, 75, and 100 MHz; archive
   utilization, timing summary, and WNS. The 100 MHz gate is WNS >= 0 ns.
2. Program the bitstream and confirm MMCM lock, `HELLO KAT PASS` at 115200
   baud, and encrypt/decrypt responses from `h3_host/gateway_client.py`.
3. Observe PMOD `busy`, `done`, `tag_fail`, and `context_id` on a logic
   analyzer or MCU; confirm tag fail is held long enough to observe.
4. Capture workload-specific SAIF/VCD in Vivado and generate power reports.
   Compare ECO idle/low-rate traffic with PERF using identical payloads.
5. Run the simulation-closed 1 KiB and 8 KiB DMA protocol as end-to-end host
   tests on the rebuilt board artifact.
   Report UART latency separately from ASCON/DMA throughput.

Use `h3_fpga/README.md` for the build command and wiring, then record each
board result in `h3_fpga/DEMO_STATUS.md` without replacing simulation evidence.
