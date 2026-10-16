# Phase 1 — VKU45 Input Audit

Date: 2026-10-13  
Server root: `/home/thangdtc.23ce/synthesis_cnx_vku`

## Verified inputs

| Class | Selected collateral | Evidence / disposition |
|---|---|---|
| Canonical RTL | `h3_core/filelists/h3_core_rtl.f`, top `h3_soc_top` | Icarus elaboration passed from the EcoSecure root. |
| Max timing library | `LIBS/gsclib045/timing/slow_vdd1v2_basicCells.lib` | Liberty declares `PVT_1P08V_125C`, 1.08 V. |
| Min timing library | `LIBS/gsclib045/timing/fast_vdd1v2_basicCells.lib` | Liberty declares `PVT_1P32V_0C`, 1.32 V. |
| Technology LEF | `LIBS/gsclib045/lef/gsclib045_tech.lef` | Present and selected. |
| Standard-cell LEF | `LIBS/gsclib045/lef/gsclib045_macro.lef` | Present; contains 587 `MACRO` entries including BUFX4 and DFF cells. |
| RC technology | `LIBS/gsclib045/qrc/qx/gpdk045.tch` | Present and selected for physical-aware synthesis / later PnR. |
| SRAM macro views | `LIBS/lib/{max,min}`, `LIBS/lef` | Audited separately; large macro timing/physical view mismatch blocks macro mapping. |

## Configuration integrity

`config/h3_asic.env` uses explicit max/min PVT and voltage variables.  The
preflight script verifies all selected files exist and rejects a run labelled
`macro_mapped` while the macro-collateral gate remains open.

The clean rerun uses `H3_GENUS_LOCAL_CPUS=2`. Genus 23.10 was queried on the
server and accepts `set_multi_cpu_usage -local_cpu <integer>`; two CPUs are a
deliberate memory-safe setting rather than an unverified host-wide maximum.

The first exploratory Genus run predated this correction and records a stale
single PVT label.  Its report headers still identify the actual loaded
Liberties.  It is retained for runtime/QoR exploration only and does not close
the reproducible Phase-3/4 gate.

## Open gates

1. Obtain consistent Liberty/LEF views for any SRAM macro to be instantiated.
2. Finish a clean Genus run using the corrected provenance format.
3. Before PnR, resolve physical-only cell warnings from Genus and run an
   Innovus import trial using the generated netlist.
