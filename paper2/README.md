# Paper 2 Research Workspace

This directory contains the research, comparison, and implementation work for
the EcoSecure Gateway ASCON accelerator study. The project is organized into
three layers:

```text
paper2/
├── docs/                 research baseline and planning documents
├── results/              top-level comparison data
├── paper2_2/
│   ├── H1/               H1 research branch
│   ├── ecosecure_gateway/ canonical EcoSecure Gateway implementation and FPGA demo
│   └── *.md              cross-branch studies and audits
└── README.md
```

## Where to start

1. Read `paper2_2/ecosecure_gateway/docs/08_CURRENT_PHASE_STATUS.md` for the current claim
   boundary and phase status.
2. Read `paper2_2/ecosecure_gateway/README.md` for the EcoSecure Gateway architecture and application.
3. Read `paper2_2/ecosecure_gateway/PHASES.md` for the execution order.
4. Use `paper2_2/ecosecure_gateway/h3_core/scripts/run_phase0_regression.sh` for the closed
   simulation gate.
5. Use `paper2_2/ecosecure_gateway/h3_fpga/scripts/preflight.sh` before Vivado.

## Directory policy

- `paper2_2/ecosecure_gateway/h3_core`, `h3_fw`, `h3_fpga`, and `h3_host` are the active
  implementation paths. The `h3_*` names are internal compatibility names for RTL,
  firmware, and scripts; the product/project name is EcoSecure Gateway.
- `paper2_2/ecosecure_gateway/src` is retained as the legacy/pre-FPGA source branch used by
  older analysis scripts.
- `paper2_2/ecosecure_gateway/fpga/vivado_sim_bundle` is retained as a self-contained Vivado
  simulation bundle. It is not merged into the active source tree.
- Generated logs, waveforms, and numerical outputs belong in `sim_outputs/`
  or `results/`, not beside RTL source files.
- Archived dual-core/MESI analysis is reference material and is not a
  dependency of the current one-CPU PYNQ-Z2 demo.

## Claim boundary

RTL simulation claims, FPGA implementation claims, and physical board/power
measurements must remain separate. In particular, simulated ASCON/DMA
throughput must not be presented as UART or PYNQ-Z2 throughput.
