# H3 Innovus preflight for the accepted 200-MHz candidate

Date: 2026-10-15 ICT  
Accepted Genus run: `h3_200mhz_iter4_20261015_075246`

## Inputs that pass

- Innovus 23.10 is available on the server.
- Genus exported a non-empty Innovus database, netlist, SDC, SQL/common data
  and MMMC collateral.
- All 176 standard-cell masters actually mapped in `gates.rpt` exist in
  `gsclib045_macro.lef`; missing mapped standard-cell LEF masters: zero.
- The three instantiated SRAM masters (`MEM1_256X32`, `MEM2_512X32`,
  `MEM2_4096X32`) each have a matching LEF macro.
- Genus resolves all modules and binds 72 SRAM macros and 32 `TLATNCAX2`
  cells, so the vendor `memory().address_width` metadata mismatch did not
  break logical pin binding.

The broad Joules LEF-loader warnings about physical cells that are absent from
LEF include library cells not mapped into this design. The mapped-master audit
above is the relevant import preflight and passes.

## MMMC correction required before hold analysis

The Genus-generated `h3_soc_top.mmmc.tcl` creates its normal delay corner with
both `early_library_set` and `late_library_set` set to `ls_of_ld_max`. That is
adequate for the synthesis setup experiment but is not a valid fast-corner
hold setup. Innovus must use:

```text
setup/late: slow standard-cell library at 1.08 V / 125 C
hold/early: fast standard-cell library at 1.32 V / 0 C
```

The supplied SRAM `min` views are byte-identical to their `max` views, so SRAM
hold accuracy remains limited by the PDK collateral even after correcting the
standard-cell early corner.

Do not use the current generic `h3_asic/scripts/run_innovus.tcl`; it is only a
placeholder, references obsolete `$work/genus/...` paths and performs no
floorplan, PG, placement, CTS, route or extraction.

## Physical decisions still required

- floorplan/core dimensions and target utilization;
- macro arrangement and halos/channels for 72 large SRAMs;
- IO placement;
- VDD/VSS ring/stripe topology and connectivity;
- routing-layer policy and macro pin access;
- CTS treatment of the main clock and 32 SRAM-port ICG branches;
- reset-tree/recovery-removal handling for `fabric_rst_n` and `dma_rst_n`;
- placement repair for CPU control fanout and UART-boot/IMEM capacitance.

The pre-layout +208.6-ps setup margin is small enough that placement and CTS
feedback should precede any further RTL power experiment.

