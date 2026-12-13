# EcoSecure Gateway

> **Current source of truth:** read [docs/00_PROJECT_SOURCE_OF_TRUTH.md](docs/00_PROJECT_SOURCE_OF_TRUTH.md) first, then [docs/08_CURRENT_PHASE_STATUS.md](docs/08_CURRENT_PHASE_STATUS.md). The active FPGA design is the single-CPU `h3_core` tree; older `src/` and dual-core/MESI material is retained as legacy evidence.

Green Secure Edge Gateway using Multi-Context ASCON.

> Internal research codename: `H3`. The public-facing project and delivery
> name is **EcoSecure Gateway**. Existing `h3_*` RTL, firmware, and script
> names are retained for toolchain compatibility.

## Application framing

EcoSecure Gateway is packaged as a smart-city IC application, not only as an
ASCON accelerator experiment.

**Project title:** Green Secure Edge Gateway for Smart-City Monitoring using Multi-Context ASCON FPGA SoC

The target system is an edge gateway for urban sensor networks. A laptop dashboard or host sends sensor packets to an FPGA SoC. The FPGA contains a RISC-V SoC and a multi-context ASCON accelerator. Each sensor group owns a security context, so the gateway can switch between sessions with `CONTEXT_SEL` instead of reloading the full key/nonce/state every time.

Smart-city mapping:

| Context | Sensor group | Example payload | Purpose |
| ---: | --- | --- | --- |
| 0 | Air quality | PM2.5, CO2, temperature, humidity | Continuous environmental monitoring |
| 1 | Parking | slot id, occupied/free, timestamp | Frequent small packets |
| 2 | Water | pH, turbidity, water level | Integrity-critical monitoring |
| 3 | Street light | power, dim level, fault flag | Secure control command |

The current RTL prototype implements 2 context banks. This is enough to prove the mechanism. A 4-context version is a direct extension for the final smart-city demo.

## Technical core

The gateway adds a Context Register File (CRF) to the ASCON register interface:

- `CONTEXT_SEL` at offset `0x008`.
- 2 banked contexts for mode, length, key, nonce, plaintext, ciphertext, tag, and AD metadata.
- Active-context latch at `core_start` / `dma_start` so output is not corrupted if firmware changes `CONTEXT_SEL` while the core is busy.
- `context_id` sideband/debug path into DMA.
- Firmware helper: `ascon_select_context(context_id)`.

## Current implementation status

The active implementation is a single-CPU RISC-V SoC with two physical ASCON
contexts, UART control, and an ASCON DMA path. The accepted board baseline is
the 20 MHz PYNQ-Z2 image. Current source changes for WFI/ECO and DMA require a
new board regression before they become board claims.

Detailed evidence and claim boundaries are maintained in
`docs/08_CURRENT_PHASE_STATUS.md`.

## Historical simulation baseline

| Test | Status | Main proof |
| --- | --- | --- |
| `test_dualcore_h3_context` | Historical PASS | Context 0 and context 1 were independent on the archived dual-core coherent SoC |
| `test_dualcore_h3_benchmark` | Historical PASS | Context-switch interval and RTL select latency were measured on the archived branch |

Key results:

| Metric | Value |
| --- | ---: |
| Functional proof cycles | 124220 |
| Active crypto latency | 13 cycles/context |
| Active throughput for 8B context | 492.31 Mbps at 100 MHz |
| Firmware-visible context switch | 36 cycles |
| RTL context select latency | 1 cycle |
| No-CRF reload lower-bound | 432 cycles |
| Control overhead reduction | 12.0x |

## Fair comparison headline

EcoSecure Gateway does not make the ASCON datapath itself faster. Its benefit
is avoiding repeated context reloads for multi-sensor/multi-session workloads.

| Payload | EcoSecure + context select | No-CRF reload lower-bound | Speedup |
| ---: | ---: | ---: | ---: |
| 128B | 128 cycles / 800.00 Mbps | 524 cycles / 195.42 Mbps | 4.09x |
| 256B | 196 cycles / 1044.90 Mbps | 592 cycles / 345.95 Mbps | 3.02x |
| 512B | 348 cycles / 1177.01 Mbps | 744 cycles / 550.54 Mbps | 2.14x |
| 1024B | 620 cycles / 1321.29 Mbps | 1016 cycles / 806.30 Mbps | 1.64x |

## Project areas

| File | Purpose |
| --- | --- |
| `h3_core/` | Canonical RTL, testbenches and Phase 0 regression |
| `h3_fpga/` | PYNQ-Z2 build, timing and bring-up |
| `h3_fw/` | Firmware and generated images |
| `h3_host/` | UART host client and reference verification |
| `h3_asic/` | Separate ASIC synthesis/physical-design evidence |
| `docs/` | Current status, claims, roadmap and reports |
| `specs/` | Hardware specifications |
| `src/`, `archive/`, `docs/reference/legacy/` | Historical/reference material |

## Next step before FPGA

1. Rebuild and board-test the current WFI/ECO source.
2. Close 1 KiB and 8 KiB DMA end-to-end on PYNQ-Z2.
3. Close the 100 MHz FPGA gate, then pursue the 150 MHz release target.
4. Add the ESP32/sensor producer and dashboard after the secure path is stable.
5. Keep 4-context expansion and deeper power optimization as optional follow-up work.

## Current IP completion status

The source of truth for current implementation state, acceptance criteria, measured simulation baseline, and the order of work is [08_CURRENT_PHASE_STATUS.md](docs/08_CURRENT_PHASE_STATUS.md) and [ascon_ip_implementation_status.md](docs/reference/ascon/ascon_ip_implementation_status.md).

Before FPGA work, close the canonical mode/AD DMA correctness, AXI/security error handling, and functional verification release gates listed there.
