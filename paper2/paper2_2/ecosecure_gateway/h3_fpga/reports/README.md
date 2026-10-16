# FPGA Implementation Runs

Each child directory is one immutable Vivado evaluation run. Keep the raw
`.rpt` files, a concise `RUN_SUMMARY.md`, and the run ID used by the build
script. Do not overwrite a prior run.

`power_vectorless_impl.rpt` is an FPGA implementation estimate only. It is
not a workload-derived ECO/PERF comparison and not a board power measurement.

Current records:

- `fpga_eval_20261011_initial_12jobs`: invalid 100 MHz implementation;
  cache multi-driver discovered.
- `fpga_eval_20261011_reset_fix_12jobs`: multi-driver fixed, but 100 MHz
  still fails timing and congestion is high.
- `fpga_eval_20261011_dcache_ram_12jobs`: simulation-validated synthesis-only
  experiment; netlist matches Run 02, so place/route was stopped.
- `fpga_eval_20261011_linecache_10jobs`: cache-line RAM inferred and Phase 0
  regression passed; routed 100 MHz still fails, with the ASCON-to-DMA control
  path now the worst setup path.

