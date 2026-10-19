# H3 DMA SRAM-FIFO v8 — Pre-Genus Gate

Date: 2026-10-16 ICT

## Purpose and decision state

V7 remains the accepted 250-MHz functional/timing reference. V8 is an
isolated active-power candidate that replaces only the register-array storage
of the DMA read/write FIFOs with explicit SRAM-compatible storage. It is now
**PASS pre-Genus** and uploaded, but it is not yet accepted for power, area or
physical design.

The FIFO capacities remain unchanged:

- read FIFO: 64 entries × 64 bits;
- write FIFO: 128 entries × 64 bits;
- FWFT interface, ordering, full/empty behavior and one-pop-per-cycle contract
  remain unchanged.

## RTL implementation

`sync_fifo` now has an opt-in `USE_SRAM_BACKEND` parameter. The two canonical
DMA FIFOs enable it when their configured depth is at most 512. Larger special
test configurations automatically keep the original register-array backend.

The SRAM backend uses two `h3_sram_1r1w_512x32` stores in parallel for each
64-bit FIFO. A first-word bypass register removes macro-dependent
read-during-write behavior after an empty push. On an accepted pop with more
than one entry, the SRAM read address is set to `rd_ptr+1` before the active
edge; the synchronous macro output therefore becomes the next FWFT head after
that edge. The read-port ICG is enabled only for this look-ahead read, not on
every non-empty cycle.

This preserves simultaneous push/pop throughput. No FIFO depth reduction,
DMA FSM edit, ASCON datapath edit, CPU timing edit or global inferred clock
gating is included.

## Functional evidence

| Gate | Result |
| --- | --- |
| Whole-SoC Verilator lint/elaboration | PASS |
| Directed FIFO, behavioral wrapper | PASS |
| Directed FIFO, `ASIC_SRAM_MACRO` plus pin-compatible macro model | PASS |
| 250-MHz firmware DMA encrypt/decrypt/tamper | PASS |
| Active DMA window | **1,158 cycles**, unchanged from v7 |
| Consolidated server Xcelium regression | **16/16 PASS** |
| DMA stress in consolidated regression | **7/7 PASS**, 128 B through 8 KiB |
| Standalone AON/reset/ICG checks | 68/68 PASS; still not integrated |

Server regression:

```text
/home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705/
  h3_asic/work/xrun_pre_cdc_20261016_205854/RUN_SUMMARY.txt
```

Matched pre-Genus power activity is preserved at:

```text
h3_asic/work/xrun_250mhz_dma_sram_fifo_v8/
  h3_dma_active_1024_250mhz_dma_sram_fifo_v8.power.vcd
```

Its interval is 4.636 us at 250 MHz and represents the same 1-KiB/1,158-cycle
transaction contract used for v7.

## Expected synthesis delta and acceptance gate

V7 contains 72 SRAM macros and 32 explicit SRAM-port ICGs. V8 is expected to
add four `MEM2_512X32` macros and eight port ICGs, producing approximately 76
macros and 40 explicit ICGs. Genus must verify these counts and must not leave
the FIFO arrays as thousands of flops.

The available 512-word macro is larger than either logical FIFO: the read FIFO
uses 12.5% and the write FIFO uses 25% of each macro depth. Therefore v8 is
accepted only if matched Joules shows a useful reduction in:

1. WR/RD FIFO dynamic power;
2. SoC dynamic energy per 1-KiB transaction;
3. standard-cell count/area;

while preserving 1,158 cycles and PD-accepted timing direction. The supplied
Liberty assigns placeholder `100 mW` leakage to every SRAM macro, so the
expected additional `0.4 W` reported leakage must be separated from dynamic
energy and must not be treated as a silicon leakage result.

Reject v8 if the macro/ICG internal energy outweighs the removed FIFO-flop
energy, timing becomes unsuitable, macro mapping is wrong, or throughput
changes. In that case restore v7 and investigate a smaller characterized
memory compiler macro or banked latch/register implementation.

## User-controlled Genus step

The source and script are already uploaded. Genus has intentionally not been
launched by the assistant. Run:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
source ~/.tool_setup.csh
genus -f h3_asic/scripts/run_genus_250mhz_dma_sram_fifo_v8.tcl
```

After completion, inspect timing/DRC, macro and ICG counts, unresolved modules,
area and critical path. Only then run Joules with the v8-matched VCD and compare
against v7 `0.404140 uJ` per transaction and FIFO dynamic `8.557/4.197 mW`.
The prepared scripts automatically select the newest completed v8 run:

```csh
csh h3_asic/scripts/run_joules_250mhz_dma_sram_fifo_v8.csh
csh h3_asic/scripts/run_joules_250mhz_dma_sram_fifo_v8_deep.csh
```

## AON/WFI scope

AON/WFI/domain gating remains a separate idle-energy candidate. It is not
mixed into v8, because active-DMA FIFO energy and idle-domain energy require
different workloads and acceptance criteria.
