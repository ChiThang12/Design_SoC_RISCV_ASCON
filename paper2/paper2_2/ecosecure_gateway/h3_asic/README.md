# H3 ASIC Flow

This directory is the ASIC-only flow for the canonical EcoSecure RTL. It is
kept separate from `h3_fpga/`: FPGA timing/power reports must not be mixed
with ASIC power claims.

Follow [ASIC_FLOW_GUIDE.md](ASIC_FLOW_GUIDE.md) for the complete execution
order. `SERVER_HANDOFF.md` records the non-secret server context for future
sessions.

## Flow

```text
RTL + technology libraries
  -> Genus synthesis
  -> Innovus place and route
  -> SPEF/parasitic extraction
  -> Voltus or Joules power analysis
  -> matched ECO/PERF comparison
```

The current design is **not yet clock-gated**. The first ASIC run should
establish a baseline. Clock gating or other power RTL changes must be separate
experiments, each followed by simulation, synthesis, timing, and power.

## Inputs to provide

Copy technology files to a server-local directory and set the variables in
`config/h3_asic.env` (do not commit foundry data):

- standard-cell `.lib`/`.db` for every PVT corner;
- standard-cell LEF and technology LEF;
- extraction/QRC technology files;
- SRAM macro LEF, Liberty, and black-box Verilog, if memories are mapped to macros;
- Cadence installation commands or module setup;
- target voltage, frequency, process corners, and operating conditions;
- clock/reset and IO assumptions for the ASIC top.

## Commands

From this directory on the server:

```bash
cp config/h3_asic.env.example config/h3_asic.env
$EDITOR config/h3_asic.env
bash scripts/check_inputs.sh

# Baseline synthesis
genus -batch -files scripts/run_genus.tcl

# Physical implementation, after synthesis succeeds
innovus -batch -files scripts/run_innovus.tcl

# Power requires a matching VCD/SAIF and the post-route database.
voltus -files scripts/run_power.tcl
```

The commands are intentionally conservative placeholders until the process
library and the server's Cadence version are known. The scripts archive input
paths, tool versions, git revision, timing, area, and power provenance.

## Claim boundary

RTL/pre-layout power is an estimate. Post-route power with extracted SPEF and
matched activity is the preferred ASIC result. Report dynamic, leakage, total
power, energy per packet, clock frequency, voltage, PVT corner, activity source,
and observation window separately for ECO and PERF.
