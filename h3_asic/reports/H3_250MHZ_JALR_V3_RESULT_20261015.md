# H3 250-MHz JALR fast-path v3 result

Date: 2026-10-15 ICT  
Genus run: `h3_250mhz_jalr_fastpath_v3_20261015_212121`  
Decision: CPU/JALR topology improvement accepted into the RTL chain; full candidate rejected for PD margin

## Result

- Period / uncertainty: `4.000 ns / 0.100 ns`.
- WNS: `+13.7 ps`; TNS / violating paths: `0 / 0`.
- Leaf / sequential / combinational: `92,114 / 28,733 / 63,381`.
- Cell area: `38,604,472.364 um2`.
- Transition / capacitance / fanout violations: `229 / 552 / 175`.
- Structure: 20 `MEM1_256X32`, 48 `MEM2_4096X32`, four
  `MEM2_512X32`, and 32 `TLATNCAX2` ICG cells.

The JALR path is no longer critical. The new worst path is:

```text
ASCON slave context-select register
  -> selected ad_len
  -> AD beat rounding/arithmetic
  -> DMA read-issued comparison/control
  -> rd_blocks_sent[23] D
```

The path arrives at about `3.807 ns`; setup plus uncertainty leaves only
`13.7 ps`. V3 therefore demonstrates that the CPU local fix worked, but it
does not satisfy the project requirement of at least `+0.3 ns` pre-layout
margin. Joules was intentionally skipped because this netlist is not eligible
for PD selection.

## Next controlled candidate

DMA configuration-snapshot v4 latches rounded AD beat/block counts and final
byte count at `dma_start`. During a transaction, the counter feedback no
longer traverses the context register-bank mux and `ad_len` rounding logic.
This also makes in-flight DMA behavior independent of later software register
updates. No data-cycle, macro, clock-domain or pipeline-stage change is made.

Verification before synthesis:

- whole-SoC Verilator elaboration: PASS;
- server Xcelium 250-MHz 1-KiB encrypt/decrypt/tamper: PASS, 1,158 cycles;
- matched ECO firmware packet profile: PASS;
- matched PERF firmware packet profile: PASS.

User-run command:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
source ~/.tool_setup.csh
genus -f h3_asic/scripts/run_genus_250mhz_dma_cfg_snapshot_v4.tcl
```

Accept only with WNS at least `+0.3 ns`, TNS zero, correct macro structure and
unchanged 1,158-cycle DMA behavior. Otherwise retain the accepted 200-MHz DB
for PD and treat 250 MHz as requiring broader DMA/pipeline architecture work.
