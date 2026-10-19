# H3 CPU-only ICG Stage-B result — 2026-10-17

Status: **functional PASS; nominal 250-MHz timing PASS; matched Joules idle benefit PASS; CDC/CTS signoff open.**

## Scope

This run is the explicit CPU0 WFI clock-gating candidate. It retains the v8
SRAM-FIFO implementation and its 40 SRAM-port ICG cells, adds one CPU ICG
cell, and does not enable global inferred clock gating. Only CPU0 receives the
gated clock; DMA, ASCON, UART, SRAM wrappers and the fabric remain on `clk`.

Run directory:

```text
h3_asic/work/runs/h3_250mhz_cpu_icg_stageb_20261017_081231
```

## Genus structural and timing evidence

| Metric | v8 reference | CPU-ICG Stage B | Delta / decision |
| --- | ---: | ---: | --- |
| Clock target | 4.000 ns | 4.000 ns | 250 MHz retained |
| WNS | +44.4 ps | +18.9 ps | PASS, but -25.5 ps margin |
| TNS / violating paths | 0 / 0 | 0 / 0 | PASS |
| Leaf instances | 70,043 | 70,069 | +26 |
| Sequential instances | 16,688 | 16,696 | +8 |
| Cell area | 39,126,943.514 um2 | 39,127,066.634 um2 | +123.120 um2 (+0.000315%) |
| Total area | 39,222,078.682 um2 | 39,222,239.928 um2 | +161.246 um2 (+0.000411%) |
| SRAM macros | 76 | 76 | unchanged |
| SRAM-port ICG | 40 `TLATNCAX2` | 40 `TLATNCAX2` | unchanged |
| CPU ICG | none | 1 `TLATNTSCAX2` | mapped correctly |
| Max-transition / capacitance / fanout DRC | 241 / 552 / 173 | 240 / 552 / 181 | pre-layout open; fanout +8 |

The mapped netlist contains `TLATNTSCAX2 u_icg` under
`u_aon_clock_reset_ctrl/u_cpu_icg`, and `u_cpu0` is connected to `clk_cpu`.
Thus the ICG was not optimized away. `write_sdc` exports only root clock
`clk`; Genus propagates the same-period clock through the recognized latch
ICG and therefore reports the CPU paths in the `clk` group rather than as a
separate `clk_cpu` group. Timing lint reports no generated-clock waveform
issue. This is acceptable for this pre-layout screen, but CTS/STA must retain
and explicitly audit the ICG branch and enable checks.

The worst setup path remains CPU forwarding/ALU/IFU logic; it is not the ICG
enable or wake control. The new candidate is therefore functionally and
structurally valid, but its +18.9-ps margin is too thin to replace the v7
timing/PD reference (+44.4 ps) before physical implementation.

## Functional evidence

Server Xcelium regression `xrun_pre_cdc_20261017_075812` passes 19/19 groups,
including the full UART/context/ECO workload with ICG enabled. The dedicated
idle capture verifies gate/wake behavior and writes a 50,000-cycle (500-us at
100 MHz simulation clock) full-SoC VCD:

```text
h3_asic/work/xrun_activity/h3_cpu_icg_idle.vcd
```

## Next action: Joules idle evidence

Joules completed successfully on the Stage-B Genus database with the matched
500-us ECO/WFI VCD. The mapped activity is valid (`STIM-0013`, no errors) and
the report recognizes 41 architectural ICG cells: one CPU ICG and 40 SRAM-port
ICGs.

| Idle-window power component | Result |
| --- | ---: |
| CPU0 internal + switching | **26.275 uW** |
| CPU ICG internal + switching | **0.401 uW** |
| Whole-chip dynamic (internal + switching) | **28.099 mW** |
| Whole-chip leakage | **7.60003 W** |
| Whole-chip reported total | **7.62813 W** |

The CPU result confirms that the gated WFI interval reaches a very-low dynamic
state. It is not yet a percentage saving claim because an otherwise identical
**ungated** idle VCD/DB pair has not been measured. In particular, the
`7.600 W` SRAM leakage is 99.63% of the reported total and comes from the
current placeholder macro Liberty collateral; it must not obscure logic/clock
optimization or be treated as signoff leakage. Joules also reports its
multimode clock-gating check disabled during power computation; that is a
power-tool setting, not a functional/STA approval. Gate enable checks still
need CTS/post-route STA review.

The reproducible command is:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
csh h3_asic/scripts/run_joules_250mhz_cpu_icg_idle.csh
```

## Matched ungated reference — completed

The required comparison activity now exists and passes on server Xcelium. It
uses the same testbench, ECO/WFI firmware state, reset/boot sequence and
50,000 root-clock-cycle observation window as the gated capture:

| Capture | CPU-gate feature | VCD window | Result |
| --- | --- | --- | --- |
| `h3_cpu_icg_idle.vcd` | enabled | `#148385000`--`#648375000` | PASS, CPU clock stopped |
| `h3_cpu_ungated_idle.vcd` | disabled | `#148385000`--`#648375000` | PASS, CPU remains WFI with clock enabled |

The ungated reference deliberately retains the explicit CPU ICG RTL cell but
sets `ENABLE_CPU_WFI_ICG=0`; therefore the cell remains permanently open. This
keeps macro mapping, ICG overhead, AON plumbing and testbench activity matched,
isolating only the benefit of stopping CPU clock pulses in WFI.

The user-run matched DB completed as:

```text
h3_asic/work/runs/h3_250mhz_cpu_icg_ungated_ref_20261017_093420
```

It maps exactly the same 76 SRAMs, 40 SRAM ICGs and one `TLATNTSCAX2` CPU ICG
as Stage B. Its ICG enable is hard-wired `1'b1`, while the gated candidate has
functional enable control. At 250 MHz it has WNS `+10.5 ps`, TNS `0`, no
violating setup path, and total area `39,222,198.978 um2`; the gated candidate
has WNS `+18.9 ps` and total area `39,222,239.928 um2`.

Matched Joules completed successfully for both 500-us VCD windows:

| Metric | Ungated reference | CPU ICG gated | Improvement from ICG |
| --- | ---: | ---: | ---: |
| CPU0 dynamic power | 1.468107 mW | 0.026274 mW | **-98.2103%** |
| CPU0 idle energy / 500 us | 0.734053 uJ | 0.013137 uJ | **-0.720916 uJ** |
| SoC dynamic power | 29.540688 mW | 28.098659 mW | **-4.8815%** |
| SoC idle dynamic energy / 500 us | 14.770344 uJ | 14.049329 uJ | **-0.721015 uJ** |
| Reported total power | 7.62957 W | 7.62813 W | not signoff-valid |

The near-identical `0.721 uJ` CPU and SoC savings show that the measured
benefit is specifically the stopped CPU clock rather than an activity or
database mismatch. Both runs retain the same placeholder SRAM leakage
(approximately 7.600 W), so total-power comparison remains non-signoff.

## Decision

**Keep CPU-only WFI ICG as the accepted idle-power feature and canonical PD
handoff configuration.** It has matched functional, structural, timing and
Joules benefit. A fresh Stage-B active-DMA measurement also preserves 1,158
cycles at 250 MHz (`1.768566 Gbit/s`) and reports `89.660390 mW` dynamic,
`0.415666 uJ` per 1-KiB packet. It does not improve active-DMA throughput by
design; its value is idle energy. PD now owns CTS/post-route STA and physical
margin recovery under the project criterion that positive WNS is sufficient.

The reproducible ungated Joules command was:

```csh
setenv H3_UNGATED_RUN_DIR /home/thangdtc.23ce/ecosecure_gateway_h3_asic/work/runs/h3_250mhz_cpu_icg_ungated_ref_20261017_093420
csh h3_asic/scripts/run_joules_250mhz_cpu_icg_ungated_idle.csh
```

Do not compare either idle result with active-DMA 1-KiB energy. Before PD
signoff, run CTS/post-route STA with explicit audit of the CPU ICG enable,
test-enable and generated-clock propagation.
