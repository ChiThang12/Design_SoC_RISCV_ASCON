# H3 Joules-first screening plan — 2026-10-14

The two completed Genus runs are preserved and must not be overwritten:

- `h3_syn_20261013_202839`: reference macro baseline, WNS `+0.5114 ns`.
- `h3_macro_optmed_20261014_071447`: medium optimization, reported slack
  `+4.8 ps`, TNS `0`, no max-transition/max-capacitance/max-fanout violations.

## Decision

Use the baseline first for Joules screening. It has the safer timing margin and
is the correct reference for a power experiment. Run the medium candidate only
as a secondary comparison after confirming its critical path and timing units.

Joules requires a matched SAIF/VCD workload. A vectorless Genus number is not
replaced by another vectorless number. Compare identical packet data, context,
nonce, clock, voltage, PVT, active window and idle gaps for ECO/PERF.

## RTL caution

The SRAM macro wrapper already gates `CE1/CE2` for the large 1R1W and auth
stage memories. The cache macro wrapper has no explicit read-enable interface;
changing `MEM1_256X32.CE` from `1'b1` to a write-only enable would change the
read protocol and is not an acceptable low-power patch. The first safe RTL
candidate therefore needs a read-valid signal propagated from the cache
controller, followed by RTL regression and a new Genus run.

Do not claim an RTL power improvement until Joules shows a matched activity
reduction and the functional/throughput gates still pass.
