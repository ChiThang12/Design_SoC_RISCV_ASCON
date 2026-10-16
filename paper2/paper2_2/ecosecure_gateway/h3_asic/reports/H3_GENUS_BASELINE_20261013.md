# H3 Genus Macro Baseline — 2026-10-13

## Run identity

| Item | Value |
| --- | --- |
| Server run ID | `h3_syn_20261013_202839` |
| Top | `h3_soc_top` |
| Tool | Cadence Genus 23.10-p004_1 |
| Target clock | 10.000 ns / 100 MHz |
| Timing libraries | slow 1.08 V / 125 C, fast 1.32 V / 0 C |
| CPUs / efforts | 1 CPU; generic/map/opt = low/low/low |
| SRAM / clock-gating | Macro mapped / disabled |
| Stage | Pre-layout synthesis; no CTS, routing, extracted parasitics, or signoff power |

## Closed evidence

The RTL completed `syn_opt`, recovery final-report export, netlist export, SDC
export, and Innovus database export. `check_design -unresolved` reports no
unresolved references.

| Metric | Result |
| --- | ---: |
| Setup WNS | +0.5114 ns |
| Setup TNS | 0 ns |
| Setup violating paths | 0 |
| Leaf instances | 137,804 |
| Sequential / combinational | 45,124 / 92,680 |
| Cell area | 40,482,516.470 |
| Net area | 194,656.642 |
| Total estimated area | 40,677,173.112 |
| Elapsed runtime | 5,460 s (91 min) |
| Peak Genus memory | 3,539.52 MB |

## SRAM implementation evidence

The final netlist contains explicit PDK SRAM instances:

| Macro | Count |
| --- | ---: |
| `MEM1_256X32` | 48 |
| `MEM2_1024X32` | 4 |
| `MEM2_4096X32` | 48 |

This proves the large IMEM/DMEM/cache/auth-stage arrays were not flattened as
behavioral standard-cell memory in this run.

## Power claim boundary

Genus vectorless power estimates `10.9894 W` total. Memory reports `10 W`
leakage and accounts for 99.54% of total power. This is not an ASIC power
claim: it is dominated by the selected macro Liberty characterization and has
no matched ECO/PERF activity, placement, CTS, route, SPEF, or voltage-drop
analysis.

## Open implementation issues

`report design_rules` reports 5,575 max-transition violations. Therefore the
timing result is setup-clean but not implementation-clean. Hold timing and
post-route design-rule closure remain open.

## Next controlled experiment

Use `h3_asic/scripts/run_genus_next.tcl` for one isolated change:

```text
same RTL, PDK, 100 MHz target, 1 CPU, SRAM macros, and no clock gating
syn_generic = low; syn_map = low; syn_opt = medium
```

Compare WNS/TNS, max-transition count, area, runtime, macro counts, and
vectorless power only after the new run finishes.
