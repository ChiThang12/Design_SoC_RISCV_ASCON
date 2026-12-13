# EcoSecure Gateway — Project Source of Truth

Last reviewed: 2026-11-29

This file is the short source of truth for the active project. If another
document conflicts with this file or `docs/08_CURRENT_PHASE_STATUS.md`, treat
that document as historical/legacy until it is reconciled.

## Active objective

Build and demonstrate a secure smart-city edge gateway on a PYNQ-Z2 using:

- one active RV32 RISC-V CPU;
- a two-context ASCON-AEAD128 accelerator;
- an AXI-controlled direct path and an AXI-master DMA path;
- UART packet control between a host/sensor and the FPGA;
- fail-closed authenticated decryption;
- ECO/PERF activity comparison based on CPU WFI and UART FIFO-level wake.

The research claim is reduced secure-session/context-switch overhead for
multi-sensor workloads. The claim is not that the ASCON permutation itself is
universally faster than every baseline.

## Canonical implementation

| Item | Canonical path/value |
| --- | --- |
| SoC top | `h3_core/rtl/h3_soc_top.v` |
| RTL file list | `h3_core/filelists/h3_core_rtl.f` |
| Active CPU | One CPU; `ENABLE_CPU1=0` for the gateway build |
| ASCON IP | `h3_core/rtl/ascon_top.v` and its listed submodules |
| Host client | `h3_host/gateway_client.py` |
| Firmware | `h3_fw/` |
| FPGA top | `h3_fpga/rtl/h3_pynq_z2_top.v` |
| Board | PYNQ-Z2 / Zynq-7020 |
| ASIC flow | `h3_asic/`, separate from FPGA claims |

`src/` and the root-level dual-core/cache/MESI material are preserved as
legacy/reference evidence. They are not the active FPGA build input.

## Current evidence boundary

- RTL/simulation closure: closed for the documented Phase 0 tests.
- PYNQ-Z2 direct UART secure packet: board-proven at 20 MHz on the accepted
  baseline image.
- Two-context encrypt/decrypt and tampered decrypt fail-closed: board-proven
  on the accepted baseline image.
- Firmware DMA for 1 KiB/8 KiB: simulation evidence; board gate remains open.
- Current WFI/ECO source: simulation evidence; rebuild and 100-request board
  gate remain open.
- FPGA performance: 100 MHz is the first performance gate; 150 MHz is the
  release target in the current timing-closure ledger. 166/200 MHz are
  research targets only until independently routed and board-tested.
- Power: activity reduction is supported by RTL/simulation evidence; measured
  board energy and ASIC power are separate open claims.

## Execution order

1. Preserve the accepted 20 MHz functional baseline.
2. Rebuild the current source and close the WFI/ECO board gate.
3. Close 1 KiB and 8 KiB DMA on board with host reference verification.
4. Close the 100 MHz FPGA performance artifact, then pursue the 150 MHz
   release target.
5. Add ESP32/sensor and dashboard integration.
6. Report simulation, FPGA, and ASIC measurements separately.

## Documents to read first

1. `docs/00_PROJECT_SOURCE_OF_TRUTH.md`
2. `docs/08_CURRENT_PHASE_STATUS.md`
3. `docs/09_CLAIM_CLOSURE_AND_DEMO_ROADMAP.md`
4. `h3_core/README.md`
5. `h3_fpga/README.md` and `h3_fpga/PHASES.md`
6. Relevant spec under `specs/`

## Claim discipline

Do not call UART end-to-end time ASCON/DMA throughput. Do not call a Vivado
estimate board power. Do not call ASIC timing FPGA timing. Do not present the
archived dual-core/MESI results as the active single-CPU board architecture.
