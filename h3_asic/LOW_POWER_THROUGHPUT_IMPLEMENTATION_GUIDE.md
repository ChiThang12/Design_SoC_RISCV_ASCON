# H3 ASIC Low-Power + Stable-Throughput Implementation Guide

Last updated: 2026-10-14

This document consolidates the low-power techniques for H3 and assigns each
technique to the correct implementation layer. The design target is not the
lowest clock or the lowest instantaneous wattage. The target is:

```text
stable ASCON/DMA throughput
+ lower energy per secure packet
+ identical cryptographic correctness
```

The primary comparison should therefore use `throughput`, `energy/packet` and
`throughput/W`, not total watts alone.

## Tool responsibilities

| Tool/layer | Main job | H3 evidence |
| --- | --- | --- |
| RTL / microarchitecture | Create explicit enables, isolate operands, reduce unnecessary switching, define memory access policy | Simulation, functional equivalence, activity waveforms |
| Genus | Elaborate RTL, infer/insert ICG, map multi-Vt cells, size logic, screen timing/area/power | Mapped netlist, clock-gating report, timing/area/DRC, screening power |
| Joules | Compare RTL or pre-layout netlist activity using real stimulus | ECO/PERF activity comparison and hierarchy breakdown |
| Innovus | Placement, CTS, clock-gater placement/cloning, route, post-route optimization, SPEF | Post-route timing, transition/capacitance, physical area, SPEF |
| Voltus/Joules signoff | Analyze post-route dynamic/leakage/total power with matched activity | Final power, energy/packet and power breakdown |
| UPF/CPF flow | Describe voltage domains, isolation, retention and power switches | Only required if H3 adds multi-voltage or power-gated domains |

## Techniques that belong in RTL

### 1. Clock-enable coding and inferred clock gating

Write explicit register enables:

```verilog
always @(posedge clk) begin
    if (block_enable)
        state_q <= state_d;
end
```

Do not write a raw clock such as `clk & enable`. Genus/Innovus should infer or
insert a library ICG cell. A latch-based ICG prevents enable glitches from
creating unintended clock pulses.

Recommended H3 enable boundaries:

- CPU register groups while firmware is in `WFI`;
- ASCON state/datapath while no direct or DMA operation is active;
- DMA read/write engines when no transaction is pending;
- UART/FIFO counters when no byte is moving;
- performance counters unless a measurement command is active.

### 2. Operand isolation

When ASCON is idle, hold the inputs to high-toggle combinational regions such
as permutation, S-box and diffusion logic at stable values. Isolation must not
change the state sampled when an operation is active.

Acceptance requirements:

- NIST and context regressions unchanged;
- no extra critical path on the ASCON active path;
- compare switching activity with and without isolation;
- verify the first active cycle after wake-up.

### 3. SRAM chip-enable and banking

H3 already has the correct architectural direction through context banks,
auth-stage even/odd banks and macro wrappers. Add/verify the following:

- `CE` low when a macro has no read/write request;
- no unnecessary refresh/read while a FIFO is stalled;
- context select does not toggle inactive context banks;
- byte-lane write enables only activate the lanes selected by `WSTRB`.

This reduces dynamic memory power. It does not automatically reduce SRAM
leakage; that requires a macro sleep/retention capability from the PDK.

### 4. Switching reduction

Apply only where correctness and throughput are preserved:

- update counters only while active;
- hold FSM outputs in idle states;
- avoid recomputing context metadata every cycle;
- use local buffering/data reuse instead of repeated AXI transfers;
- avoid unnecessary reset toggles and datapath initialization.

Do not use approximate computing, quantization, zero-skip or reduced precision
inside ASCON. Cryptographic state, key, nonce, tag and ciphertext require exact
bit-level behavior.

## Techniques performed by Genus/synthesis

### Clock-gating insertion

The `lp_insert_clock_gating` setting must be enabled before `read_hdl` and
`elaborate`, not after synthesis has started. H3's flow must follow:

```tcl
set_attribute lp_insert_clock_gating true
read_hdl -sv $RTL_FILES
elaborate h3_soc_top
syn_generic
syn_map
syn_opt
```

The exact Genus 23.10 attribute names for minimum/maximum flop grouping,
test override and ICG cell selection must be confirmed on the server with:

```tcl
get_db -help lp_clock_gating*
help lp_clock_gating*
```

Do not assume older RTL Compiler examples use identical command names.

Required evidence when gating is enabled:

- number of gated flops/register banks;
- inserted ICG cell count and hierarchy;
- gating coverage by block;
- enable-path timing;
- scan/test override treatment;
- post-synthesis functional simulation.

### Current H3 ICG decision (2026-10-14)

The next candidate is `scripts/run_genus_icg_inferred.tcl`.  It enables
`lp_insert_clock_gating` and `lp_insert_discrete_clock_gating_logic` before
RTL elaboration, with the existing macro-mapped source, 100 MHz constraint,
one CPU and low effort unchanged.  Genus must select ICGs from the Liberty
cells marked `clock_gating_integrated_cell`; do not hard-code unverified
`ICG*`/`TLAT*` names and do not add `clk & enable` RTL.

This is a dynamic-power experiment only.  The qualified SRAM models dominate
the measured total via roughly 10 W of leakage, so acceptance is based first
on gated-cell evidence and the Joules dynamic component, then on total energy
per packet with unchanged throughput.

### Multi-Vt, sizing and logic optimization

Use HVT cells on non-critical paths to reduce leakage and keep LVT only where
needed for throughput/timing. Use downsizing and buffer removal where slack
allows. Do not optimize power before resolving H3's max-transition problem;
oversized/fanout-heavy nets can dominate both timing and dynamic power.

These are screening operations in Genus. Final cell choices must be checked
again after placement and route.

### MBFF and glitch reduction

Multi-bit flip-flop inference can reduce clock capacitance, but it depends on
library support and DFT methodology. Logic factoring and path balancing can
reduce glitches in ASCON, but must be checked against the 100 MHz critical
path and permutation latency.

## Techniques that belong in physical design

These cannot be validated correctly from RTL alone:

- power-aware placement and macro placement;
- buffer insertion and high-fanout repair;
- ICG placement/cloning during CTS;
- clock tree optimization and useful skew;
- post-route multi-Vt swaps;
- wire sizing and routing optimization;
- IR-drop, EM, crosstalk and thermal-aware analysis;
- decap and power-grid design;
- SPEF extraction and post-route power.

H3's current `5,575` max-transition violations are a signal to enter this
physical-design loop after the controlled Genus experiment. Increasing RTL
power features will not by itself close all physical transition violations.

## Power gating and UPF: defer until justified

Power gating, retention flops, isolation cells, level shifters, multi-VDD and
UPF are valid techniques but expand the design contract substantially. Use them
only if:

- a block has long idle intervals;
- the PDK supplies characterized power switches/retention/isolation cells;
- wake-up latency is acceptable;
- rush current and IR drop can be closed;
- DFT and power-aware verification are available.

For the current H3 phase, WFI, memory CE, operand isolation, synthesis ICG and
multi-Vt are lower-risk candidates. Do not claim power gating, DVFS, retention
or voltage islands without those physical artifacts.

## Joules and Voltus measurement flow

### Joules screening loop

Use Joules or an equivalent Cadence power flow after the RTL/netlist has a
representative stimulus. A conceptual flow is:

```tcl
read_libs  $LIB_FILES
read_hdl   -sv $RTL_FILES
elaborate  h3_soc_top
read_sdc   h3_soc_top.sdc
read_stimulus -file h3_eco.vcd -dut_instance tb/dut -frame_count 10
compute_power -mode time_based
report_power -by_hierarchy -levels 2
```

The exact Joules command syntax must be checked with the installed version.
Use more than one meaningful frame; a short idle-only waveform can create a
misleadingly low result. If time-based analysis falls back to average mode,
run Joules standalone and record that fact.

### Final Voltus/Joules loop

After Innovus route and SPEF:

```text
same routed netlist
+ same PVT/voltage/clock
+ same packet sequence and idle gaps
+ ECO SAIF/VCD
+ PERF SAIF/VCD
+ SPEF
```

Report separately:

- dynamic power;
- leakage power;
- total power;
- energy per packet;
- throughput and `Gbps/W`;
- memory, clock and logic breakdown;
- activity scope and observation window.

## H3 experiment order

| Experiment | Layer | Acceptance before next experiment |
| --- | --- | --- |
| Macro CE correctness | RTL + Genus | Macro count unchanged; functional regression passes |
| ASCON operand isolation | RTL + Joules | Same ciphertext/tag; switching decreases; timing does not fail |
| DMA/FIFO/CPU enables | RTL + Genus | Throughput cycle window unchanged; WNS/TNS acceptable |
| Genus inferred ICG | Genus | Nonzero useful gating coverage; post-synthesis simulation passes |
| Multi-Vt and sizing | Genus/Innovus | Leakage/dynamic improves without transition/timing regression |
| Innovus placement/CTS/route | PD | Post-route timing and transition closure |
| ECO/PERF matched power | Voltus/Joules | Lower energy/packet at same secure workload |
| Optional UPF/power gating | RTL/UPF/PD/signoff | Only after macro/PDK/DFT/wake-up feasibility is proven |

## Final success criteria

The strongest H3 result is not simply “lower W.” It is:

```text
same secure function
+ stable 100 MHz ASCON/DMA throughput
+ lower ECO energy/packet than PERF
+ reported Gbps/W improvement
+ post-route SPEF-backed timing and power
+ no plaintext leakage on authentication failure
```

Use `h3_asic/PHASE_ARTIFACT_MANIFEST.md` as the phase gate and this document
as the implementation guide for selecting the next RTL, Genus, PD or power
experiment.
