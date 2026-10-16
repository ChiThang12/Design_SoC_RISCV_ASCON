# H3 RTL candidate: configuration-aware cache pruning

Date: 2026-10-14 ICT  
Status: **local and server Xcelium gates PASS; user-run Genus pending**

## Problem addressed

The canonical ASIC configuration sets `ENABLE_CPU1=0` and `USE_ICACHE=0`, but
the old top still instantiated CPU0 I-cache, CPU1 I-cache and CPU1 D-cache.
Holding those blocks in reset is not sufficient: their SRAMs are explicit
black-box macros, so synthesis retains the physical instances and their
Liberty leakage.

## RTL change

`h3_core/rtl/h3_soc_top.v` now elaborates:

- CPU0 I-cache only when `USE_ICACHE != 0`;
- CPU1 I-cache and D-cache only when `ENABLE_CPU1 != 0`;
- idle AXI master values when a cache is absent;
- a one-cycle no-hit responder for the absent CPU1 snoop target, preventing
  the two-way snoop bus from waiting on a nonexistent cache.

CPU0 D-cache remains present because it is used by the canonical system.
No hand-written gated clock, ASCON datapath change, FIFO-depth change or
clock-gating synthesis option is included in this candidate.

## Structural evidence

Verilator 5.032 lint/elaboration passed for all three configurations:

| Configuration | `MEM1_256X32` | `MEM2_512X32` | `MEM2_4096X32` | Total |
| --- | ---: | ---: | ---: | ---: |
| canonical: CPU1 off, CPU0 I-cache off | 20 | 4 | 48 | **72** |
| CPU0 I-cache on, CPU1 off | 24 | 4 | 48 | 76 |
| dual-core + I-cache | 48 | 4 | 48 | 100 |

The accepted authstage-512 run contained 100 macros. The canonical candidate
therefore removes exactly 28 unused `MEM1_256X32` instances: 4 from CPU0
I-cache, 4 from CPU1 I-cache and 20 from CPU1 D-cache.

The full `tb_h3_firmware_uart_packet` behavioral regression also passed with
Verilator: UART packet contexts, encrypt, tamper fail-closed, POWER_MODE,
metrics and CRC-reject paths all completed successfully. Xcelium remains the
server/activity gate because its candidate VCD will be consumed by Joules.

## Expected power interpretation

The server audit confirms that every supplied SRAM Liberty, from
`MEM1_256X32` through `MEM2_4096X32`, declares
`leakage_power_unit="1mW"` and `cell_leakage_power=100`. It therefore charges
exactly `0.1 W` leakage per instance regardless of capacity. Max/min files are
byte-identical, all are labeled `1.08 V / 125 C`, and no sleep, shutdown or
retention pin is present. This explains the old result exactly:
`100 macros x 0.1 W = 10 W`.

Under this model, removing 28 instances should make reported leakage fall by
exactly `2.8 W`, from `10.0 W` to `7.2 W`. That large number is **not a credible
silicon power claim**; it is evidence that unwanted macros were removed and
that the supplied macro power values are generic/incomplete.

The architectural result remains valid: absent hardware has no leakage,
clock power or routed capacitance. Final absolute SRAM power still requires
capacity-appropriate characterized compiler views at the actual voltage and
temperature, or a separate vendor/macromodel power calculation.

## Gates before acceptance

1. **PASS:** server Xcelium full-SoC ECO and PERF packet tests pass; candidate
   VCDs are preserved under `h3_asic/work/xrun_cache_prune`.
2. **NEXT:** user runs `run_genus_cache_prune.tcl`; expected mapped count is
   72 macros.
3. Compare WNS/TNS, area, transition/fanout and macro counts to
   `h3_authstage_512_20261014_131440`.
4. Only after the new DB exists, run Joules with the candidate VCDs and report
   logic dynamic power separately from SRAM leakage.

The Joules runner now records that voltage/PVT come from Liberty views
embedded in the Genus DB. The former `0.80 V / TT_25C` environment strings
were metadata only and did not change the loaded DB corner; they have been
removed to prevent an invalid PVT claim.

ICG remains a separate, later experiment. It must not be mixed into this run.
