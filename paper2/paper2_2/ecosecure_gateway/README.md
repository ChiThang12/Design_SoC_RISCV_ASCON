# EcoSecure Gateway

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

## Simulation status

Latest simulation run: 2026-09-11.

| Test | Status | Main proof |
| --- | --- | --- |
| `test_dualcore_h3_context` | PASS | Context 0 and context 1 are independent on a dual-core coherent SoC |
| `test_dualcore_h3_benchmark` | PASS | Context switch interval, active crypto cycles, and RTL select latency are measured |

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

## Files in this package

| File | Purpose |
| --- | --- |
| `docs/reference/legacy/smartcity_simulation_plan.md` | Application mapping, test plan, pass criteria |
| `docs/reference/legacy/h3_execution_procedure.md` | Step-by-step simulation procedure |
| `scripts/run_h3_smartcity_sim.sh` | Re-runnable simulation script |
| `sim_outputs/*.log` | Latest generated simulation logs |
| `docs/reference/legacy/h3_results.md` | Functional and benchmark results |
| `docs/reference/legacy/h3_benchmark.md` | Fair throughput and context-switch benchmark |
| `results/h3_energy_proxy.csv` | Green-cost comparison table |
| `docs/reference/legacy/h3_closure_checklist.md` | RTL closure and remaining work |
| `docs/reference/legacy/h3_register_map.md` | Register-map delta for `CONTEXT_SEL` |

## Next step before FPGA

1. Keep the current RTL simulation logs as the baseline.
2. Add a host-facing command protocol for UART/USB demo.
3. Add a dashboard workload generator on the laptop.
4. Optionally extend CRF from 2 contexts to 4 contexts for the final smart-city story.
5. Add clock-enable/idle counters for a stronger green-IC claim.

## Current IP completion status

The source of truth for current implementation state, acceptance criteria, measured simulation baseline, and the order of work is [08_CURRENT_PHASE_STATUS.md](docs/08_CURRENT_PHASE_STATUS.md) and [ascon_ip_implementation_status.md](docs/reference/ascon/ascon_ip_implementation_status.md).

Before FPGA work, close the canonical mode/AD DMA correctness, AXI/security error handling, and functional verification release gates listed there.
