# H3 inferred-ICG experiment plan

Date: 2026-10-14 (ICT)

## Decision status

**HOLD for architecture review.**  Do not run this candidate until the H3 AON,
wake-up and clock-domain partition has been agreed.  When released, use
**Genus inferred library ICG** as a controlled fine-grain experiment.  Keep
the current RTL clock-enable coding and do not instantiate an `AND`/`OR` gate
on any clock in RTL.

The standard-cell Liberty supplied to the server has cells marked with the
`clock_gating_integrated_cell` attribute.  `lp_insert_clock_gating` therefore
lets Genus select latch-based library gates from that Liberty; the script also
enables `lp_insert_discrete_clock_gating_logic`, as in the supplied Cadence
server reference flow.  This is safer than hard-coding an unverified cell
name such as `ICGX*` or `TLAT*`.

## Controlled inputs

| Item | Value |
| --- | --- |
| Script | `h3_asic/scripts/run_genus_icg_inferred.tcl` |
| RTL base | Current area-safe auth-stage `4 x MEM2_512X32` source |
| Clock / PVT | 100 MHz / existing baseline library corner |
| Macros | enabled |
| CPU / effort | 1 CPU / low generic, map and opt effort |
| Change from authstage-512 run | `H3_ENABLE_CLOCK_GATING=1` only |

## Why this is the correct first ICG experiment

- Existing blocks already use sequential enables for FIFO pointers, DMA state,
  AXI handshakes, ASCON control/state and idle counters.  Genus can identify
  legal groups without changing functional RTL.
- No derived clock, new clock constraint, wake-up protocol or scan override is
  added by hand.
- Throughput is unchanged logically.  The experiment can still lose timing or
  area due to ICG enable paths/clock-tree loading, which is why it needs a new
  mapped netlist.

## Expected benefit and limitation

This can reduce register/clock-tree dynamic power only.  It cannot reduce the
current memory leakage floor: fixed-window Joules measured about `10.000068 W`
of SRAM leakage, or `93.06%` of total.  A successful result may therefore be
visible in the dynamic component while total watts move only modestly.

## Required acceptance evidence

1. `RUN_PROVENANCE.txt` says `clock_gating=true` and
   `clock_gating_strategy=genus_inferred_library_icg`.
2. `reports/gates.rpt` contains nonzero library gate instances (inspect
   `ICG`, `TLAT`, and/or the Liberty gate cell name).
3. WNS remains non-negative; TNS is zero; no unacceptable new design-rule
   issue is introduced.
4. The post-synthesis netlist passes the existing packet/KAT activity test.
5. Joules uses the unchanged fixed 50,000-cycle ECO/PERF VCDs and reports
   dynamic, leakage, total and energy/packet against authstage-512.

If Genus inserts zero ICG cells, do not force raw clock gates.  The next step
is a small, separately verified RTL clock-enable refactor for an idle DMA or
ASCON-control register group.
