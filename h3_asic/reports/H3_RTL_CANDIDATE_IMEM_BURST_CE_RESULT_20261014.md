# IMEM burst clock-enable candidate — final result

Date: 2026-10-14 (ICT)

## Decision

Reject this RTL candidate for the mainline. It preserved timing and macro
topology, but the matched fixed-window Joules measurement increased power.

## Change tested

`h3_core/rtl/inst_mem.v` changed the AXI/burst replica SRAM read enable from
constant `1'b1` to:

```verilog
wire bram_read_en = burst_req || (burst_state == BURST_ACTIVE);
```

The CPU fetch port was unchanged. Local ASIC-wrapper regressions passed,
including the IMEM protocol and D-cache `59/59` tests.

## Genus result

Run: `h3_imem_burst_ce_20261014_101719`

- WNS: `+511 ps`; TNS: `0`; violating paths: `0`.
- Leaf cells: `137812` versus baseline `137804`.
- Combinational cells: `92688` versus baseline `92680`.
- Cell area: `40482526.730 um²`, approximately `+10.260 um²`.
- No timing or macro-topology regression was observed.

## Matched Joules result

The ECO and PERF VCDs are the same fixed 50,000-cycle activity windows used
for the baseline comparison.

| Profile | Baseline total | Candidate total | Delta |
|---|---:|---:|---:|
| ECO | 10.746372 W | 10.777160 W | +30.788 mW |
| PERF | 10.746271 W | 10.777052 W | +30.781 mW |

Candidate dynamic (internal + switching) power is approximately `0.777150 W`
(ECO) and `0.777042 W` (PERF), versus baseline `0.746305 W` and `0.746203 W`.
Memory leakage remains approximately `10 W`, so the expected benefit from
gating one read port was not realized in this mapped macro/library model.

## Interpretation and next action

The change is functionally and timing-safe but is not a power optimization in
this flow. Possible causes include macro internal/read-enable modeling,
replicated burst activity, or extra control logic. Do not promote it to the
mainline. The next RTL experiment should target a measured logic hotspot—DMA
or FIFO/control enable behavior—while preserving the ASCON unrolled
permutation critical path. A new RTL candidate will require a user-run Genus
script before its Joules database can be evaluated.

Artifacts:

- Genus DB: `h3_asic/work/runs/h3_imem_burst_ce_20261014_101719/outputs_synth/h3_soc_top_innovus/syn/h3_soc_top.db`
- ECO report: `.../joules/h3_power_eco_fixed50k.vcd/power_h3_activity.rpt`
- PERF report: `.../joules/h3_power_perf_fixed50k.vcd/power_h3_activity.rpt`
