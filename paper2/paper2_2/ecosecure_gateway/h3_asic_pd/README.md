# H3 ASIC PD handoff — CPU-ICG Stage B

This is a self-contained **frozen RTL/synthesis handoff package** for the
accepted 250-MHz H3 configuration. It is intentionally separate from the
active development tree. Do not replace its source from a later RTL revision
without regenerating `SOURCE_SHA256SUMS.txt` and the reference evidence.

## Frozen identity

| Item | Value |
| --- | --- |
| Top | `h3_soc_top` |
| Canonical Genus run | `h3_250mhz_cpu_icg_stageb_20261017_081231` |
| Clock | 250 MHz / 4.000 ns |
| CPU ICG | explicit `TLATNTSCAX2`, enabled by `H3_ENABLE_CPU_WFI_ICG` |
| SRAM ICG | 40 explicit `TLATNCAX2` cells |
| SRAM mapping | 76 macros: 20 `MEM1_256X32`, 8 `MEM2_512X32`, 48 `MEM2_4096X32` |
| Global inferred clock gating | disabled |
| Timing | WNS `+18.9 ps`, TNS `0`, zero setup violations |
| RTL checksum against server run | matched before package creation |

## Directory map

```text
src/rtl/                  frozen synthesizable SystemVerilog RTL (82 files)
src/filelists/            PD-local RTL filelist
constraints/              canonical 250-MHz CPU-ICG SDC
tcl/                      standalone reproducible Genus Tcl
reference/genus/          canonical reports, mapped netlist, exported SDC, DB
SOURCE_SHA256SUMS.txt     source integrity manifest
REFERENCE_SHA256SUMS.txt  integrity manifest for captured Genus evidence
```

`reference/genus/outputs_synth/h3_soc_top.vg` is the exact mapped netlist
exported by the canonical Genus run. `h3_soc_top.db` is included for
Cadence-flow reference only; it was written by Genus 23.10-p004_1.

## Required external PDK collateral

Licensed PDK files are not copied into this package. Before replaying Genus,
set `H3_PDK_ROOT` to a root containing:

```text
gsclib045/timing/{slow_vdd1v2_basicCells.lib,fast_vdd1v2_basicCells.lib}
gsclib045/lef/{gsclib045_tech.lef,gsclib045_macro.lef}
gsclib045/qrc/qx/gpdk045.tch
lib/{max,min}/{MEM1_256X32,MEM2_512X32,MEM2_1024X32,MEM2_4096X32}_slow.lib
lef/{MEM1_256X32,MEM2_512X32,MEM2_1024X32,MEM2_4096X32}.lef
```

## Replay command

The Tcl reproduces the frozen low-effort, one-CPU Genus screen and writes to
`work/runs/`. It does not enable global inferred gating.

```csh
cd <path>/h3_asic_pd
csh
source ~/.tool_setup.csh
setenv H3_PDK_ROOT /path/to/LIBS
genus -f tcl/run_genus_pd_handoff.tcl
```

For PD implementation, use the frozen mapped netlist plus exported SDC under
`reference/genus/outputs_synth/`, or regenerate only after agreeing the PDK
corner/library setup. CTS/post-route STA must audit the CPU ICG branch,
enable/test handling, generated-clock propagation and physical DRC.

## Power/performance context

At 250 MHz, matched Xcelium/Joules evidence reports 1-KiB DMA in 1,158 cycles
(`1.768566 Gbit/s`), active dynamic energy `0.415666 uJ/packet`, and a CPU-ICG
idle saving of `0.721015 uJ` over 500 us. SRAM leakage in the provided
screening Liberty is placeholder collateral and is not power-signoff data.
