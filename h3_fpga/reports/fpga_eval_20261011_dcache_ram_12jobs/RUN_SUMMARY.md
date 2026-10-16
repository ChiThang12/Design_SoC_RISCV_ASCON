# Run 03: Resetless Cache-Data Experiment

## Configuration

| Item | Value |
| --- | --- |
| Run ID | `fpga_eval_20261011_dcache_ram_12jobs` |
| Change under test | Remove data-array reset; tag state remains reset-invalid |
| Requested jobs | 12 |

## Result

The functional cache regression passed 59/59 checks and the full FPGA
preflight passed. Synthesis produced the same netlist checksum as Run 02
(`d5cd3e78`) and the same 200 critical synthesis warnings. The run was
intentionally stopped before place/route because it could not yield a new
implementation result.

## Conclusion

Removing the reset alone does not change implementation because the current
cache needs one write plus five combinational read views. Vivado cannot infer
this structure as distributed or block RAM. A genuine PPA improvement requires
an architectural change: synchronous registered read(s), serialized eviction
readout, or a dedicated memory primitive wrapper. No PPA result is claimed for
this experiment.
