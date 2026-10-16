# EcoSecure Gateway Vivado Simulation Bundle

Internal compatibility name: `H3`.

This bundle is a self-contained copy of the H3 RTL/testbench/vector tree for
one final Vivado/XSim check before FPGA implementation.

Clean RTL source snapshot:

```text
src/
```

`src/` is intentionally Vivado-friendly: it contains design RTL `.v` files
only. Testbenches, vectors, Python helpers, docs, and generated waveforms are
kept under `sim/`.

Reference logs from the Icarus pre-FPGA run:

```text
logs/
```

The `logs/` folder also includes the latest smart-city dual-core H3 context and
benchmark logs from the root SoC regression harness.

## What Was Verified Before Packaging

The original H3 tree was tested with:

```bash
bash paper2/paper2_2/ecosecure_gateway/scripts/run_h3_src_pre_fpga_sim.sh
```

Result summary:

| Case | Result |
| --- | --- |
| SoC top elaboration | PASS |
| NIST no-AD smoke | PASS |
| NIST AD16 smoke | PASS |
| NIST boundary matrix | 74 PASS, 0 FAIL |
| AXI slave regression | 161 PASS, 0 FAIL |
| DMA directed regression | 76 PASS, 0 FAIL |
| DMA AD end-to-end image regression | 24 PASS, 0 FAIL |
| DMA stress 128 B to 8 KiB | 7 PASS, 0 FAIL |
| Dual-core H3 context isolation | PASS |
| Dual-core H3 context-switch benchmark | PASS, 36-cycle FW interval, 1-cycle RTL select |

## Run With Vivado XSim

From a shell with Vivado tools in `PATH`:

```bash
cd <project>/paper2/paper2_2/ecosecure_gateway/fpga/vivado_sim_bundle
vivado -mode batch -source script/run_xsim_h3_pre_fpga.tcl
```

From Vivado Tcl Console, you can source the root launchers:

```tcl
source source_create_project_h3.tcl
source source_run_synth_h3.tcl
source source_run_xsim_h3.tcl
source source_all_h3.tcl
```

From WSL, copy the bundle to your Windows D: project tree with:

```bash
bash script/copy_bundle_to_d.sh
```

Then on Windows, run from:

```text
D:\PRJ_SoC\Multi-Context ASCON Accelerator\paper2\paper2_2\ecosecure_gateway\fpga\vivado_sim_bundle
```

```bat
script\run_vivado_h3_windows.bat
```

The Tcl runs these XSim cases:

- `soc_top_elab`
- `nist_core_no_ad`
- `nist_core_ad16`
- `nist_core_boundary`
- `axi_slave`
- `dma_directed`
- `dma_ad_e2e`
- `dma_stress_128b_to_8k`

## Important Notes

- The current target source is the reduced H3 SoC, not root `soc_top.v`.
- `src/soc_top.v` is the H3 SoC core top; use `src/pynq_z2_h3_top.v` as the
  PYNQ-Z2 implementation top.
- Add `h3_vivado_filelist.f` or all `src/*.v` as Vivado design sources.
- Vivado helper scripts live under `script/`:
  - `script/create_project_h3.tcl`
  - `script/run_synth_h3.tcl`
  - `script/run_xsim_h3_pre_fpga.tcl`
- Do not add `sim/tb/*.v` as design sources; those are simulation-only.
- The RTL is file-based now: module `include` directives were removed to avoid
  duplicate module definitions when Vivado compiles every `.v` source.
- Simulation vectors live under `sim/data/` and `sim/support/`.
- FPGA memory inference hints are present in RTL:
  - IMEM/DMEM/large ASCON staging/FIFOs: `ram_style = "block"`
  - cache/tag/BHT/small UART FIFO arrays: `ram_style = "distributed"`
- PYNQ-Z2 implementation defaults to `pynq_z2_h3_top` and
  `constraints/pynq_z2_h3_100mhz.xdc`: 125 MHz board oscillator -> MMCM ->
  100 MHz SoC. Connect a 3.3 V USB-UART adapter to PMOD JA: `W18` (FPGA TX
  to adapter RX), `W19` (FPGA RX from adapter TX), and GND.
- `src/soc_hs.v` and `constraints/soc_hs_pynq_z2_150mhz.xdc` are retained as
  legacy reference only; they are not the default build target.

## Manual Icarus Reference

If you want to sanity-check the bundle outside Vivado:

```bash
cd src
iverilog -g2005 -s soc_top -o /tmp/h3_soc_top_elab.vvp *.v
iverilog -g2005 -s tb_ascon_core_nist_smoke -o /tmp/h3_nist_no_ad.vvp *.v ../sim/tb/tb_ascon_core_nist_smoke.v && vvp /tmp/h3_nist_no_ad.vvp
iverilog -g2005 -DNIST_AD16 -s tb_ascon_core_nist_smoke -o /tmp/h3_nist_ad16.vvp *.v ../sim/tb/tb_ascon_core_nist_smoke.v && vvp /tmp/h3_nist_ad16.vvp
iverilog -g2005 -s tb_ascon_dma_pipeline_tput -o /tmp/h3_dma_stress.vvp *.v ../sim/tb/tb_ascon_dma_pipeline_tput.v && vvp /tmp/h3_dma_stress.vvp
```
