# Auth-stage 512-word macro candidate — final pre-layout result

Date: 2026-10-14 (ICT)

## Decision

Keep as an **area-safe structural option**, but do not claim it as a low-power
improvement. The current PDK Liberty power models assign identical power to
`MEM2_512X32` and `MEM2_1024X32` for this activity.

## Functional and collateral gates

- `MEM2_512X32` max/min Liberty and LEF collateral: PASS.
- Xcelium macro-mode `tb_h3_auth_stage_sram`: PASS.
- Macro-mode full-SoC boot is not a valid gate because the existing IMEM macro
  simulation model does not preload firmware and stops at reset PC; this is
  independent of the auth-stage mapping.

## Genus comparison

| Metric | Baseline `h3_syn_20261013_202839` | `h3_authstage_512_20261014_131440` | Delta |
|---|---:|---:|---:|
| WNS | +511 ps | +511 ps | 0 ps |
| TNS | 0 | 0 | 0 |
| Sequential cells | 45,124 | 45,124 | 0 |
| Combinational cells | 92,680 | 92,680 | 0 |
| Cell area | 40,482,516.470 um² | 40,164,877.204 um² | -317,639.266 um² (-0.785%) |
| Auth-stage macro mapping | 4 × `MEM2_1024X32` | 4 × `MEM2_512X32` | correct replacement |

## Matched Joules fixed-window comparison

Both databases used the existing passing, cycle-identical 50,000-cycle ECO and
PERF VCDs.

| Profile | Baseline total | Candidate total | Result |
|---|---:|---:|---|
| ECO | 10.746372 W | 10.746372 W | no measurable delta |
| PERF | 10.746271 W | 10.746271 W | no measurable delta |

Deep hierarchy confirms why: each candidate `MEM2_512X32` reports `0.1 W`
leakage plus `15.423 mW` internal, for the same `0.4 W` leakage and `61.693 mW`
internal total as the previous four `MEM2_1024X32` macros.

## Consequence

The macro replacement is timing-safe and reduces mapped area, but the qualified
Liberty views do not model a power advantage for the smaller macro. Further
low-power progress requires a different memory power model/library, a valid
low-power macro with sleep/retention capability, or post-route evidence that
the smaller footprint reduces interconnect power. Do not count this result as
an RTL dynamic-power win.
