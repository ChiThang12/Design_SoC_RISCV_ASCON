# Phase 2 — SDC Baseline Review

Date: 2026-10-13  
Constraint: `constraints/h3_soc_top.sdc`  
Scope: `h3_soc_top`, pre-layout 100 MHz baseline.

The analysis must use max `PVT_1P08V_125C` (1.08 V) and min
`PVT_1P32V_0C` (1.32 V), as declared inside the supplied Liberty files.  Do
not label this configuration TT/1.2 V/25 C.

| Item | Current constraint | Review disposition |
|---|---|---|
| Clock | `clk`, period 10.0 ns, 50% duty cycle | Present. This is an engineering baseline, not a signoff frequency target. |
| Clock uncertainty | 0.10 ns setup and hold | Present. Must be replaced by the implementation/clock methodology value before signoff. |
| Clock transition | 0.10 ns | Present baseline. |
| Reset | `por_n`, `ext_rst_n` false-path sources | Correct asynchronous-control intent for this pre-layout analysis; reset recovery/removal needs an explicit later check if required by methodology. |
| Data input delay | max 0.50 ns, min 0.00 ns; clock/reset excluded | Present but provisional: board/package/IO budget was not supplied. |
| Data output delay | max 0.50 ns, min 0.00 ns; clock/reset excluded | Present but provisional: receiver/IO budget was not supplied. |
| Electrical limits | BUFX4 drive, 0.05 load, max transition 0.50 ns, fanout 32 | Legal library cell and reasonable early estimate; must be replaced by extracted IO/macro loads for signoff. |
| Clock protection | `dont_touch_network` on `clk` | Present. CTS ownership moves to Innovus. |

## Required Phase-4 checks

1. `timing_lint.rpt` has no unconstrained sequential endpoint/startpoint
   caused by a missing clock or exception.
2. `final_constraints.rpt` has no unresolved setup, hold, max transition,
   capacitance, or fanout violation.
3. Final QoR identifies the analyzed clock group, WNS/critical slack, TNS,
   violating path count, and area.
4. Any waived path has a functional justification and explicit owner.

The exploratory Genus timing lint did identify one multiple-driver net in CPU0;
it was corrected in canonical RTL before the queued clean run. Its clean-lint
result is therefore an explicit Phase-4 gate rather than an assumed waiver.

## Exploratory lint evidence (2026-10-13)

`reports/timing_lint.rpt` from the pre-fix baseline completed after elaboration
and SDC import. It reports 74 findings:

| Finding | Count | Disposition for clean run |
|---|---:|---|
| Sequential clock pins without waveform | 68 | Associated with the Genus-reported AXI-write latch diagnostic. Must be zero, or be functionally resolved and explicitly waived. |
| Non-tristate multiple-driver net | 1 | `u_cpu0/lsu_req_fire`; fixed in canonical RTL before clean run. Must be zero. |
| Timing exception with no effect | 1 | The reset false-path has no currently matching path. Retain only with reset methodology rationale; inspect on clean run. |
| Reset inputs without external delay | 2 | Expected for asynchronous reset ports, but do not call normal IO timing closed from this result. |
| Reset inputs without external drive/transition | 2 | Expected baseline limitation; must be assigned or documented for signoff/IO methodology. |

`check_design.rpt` reports no unresolved references and no empty modules. The
clean run must retain that result while removing the fixed multiple-driver
finding.

Passing this review means the SDC is a reproducible synthesis baseline only.
It does not establish package IO timing, scan/test constraints, MMMC corners,
or post-route signoff timing.
