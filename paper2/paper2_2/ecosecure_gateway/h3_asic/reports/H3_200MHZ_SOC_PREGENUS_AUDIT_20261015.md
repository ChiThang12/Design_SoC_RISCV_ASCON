# H3 200-MHz full-SoC pre-Genus audit

Date: 2026-10-15 ICT  
Candidate: `h3_200mhz_iter4`  
Target: 200 MHz (`5.000 ns`)

## Decision

The candidate is ready for its user-run Genus timing/structure gate. It is
functionally stronger than the 100-MHz reference and removes the known
12-round ASCON timing bottleneck. No 200-MHz power claim is made yet because
the matching Genus database does not exist.

## Verified before synthesis

- Behavioral full-SoC Verilator lint/elaboration exits successfully.
- ASIC-macro full-SoC lint/elaboration with the project macro models exits
  successfully.
- There are no reported inferred-latch, multi-driver, combinational-loop or
  width warnings after the width cleanup below.
- Xcelium CPU firmware NIST KAT passes.
- Iterative-ASCON boundary regression reports `74 PASS, 0 FAIL`.
- Xcelium 1-KiB DMA encrypt/decrypt/tamper passes at a true 5-ns testbench
  clock and preserves the `1,158`-cycle active window.
- The trimmed active VCD is `5.795 us`; deterministic cycle throughput is
  `1.41485 Gbit/s`.
- The exact candidate source, SDC, scripts and reports are synchronized to
  the server and the principal RTL/script checksums match.

## RTL corrections included in this candidate

1. The ASCON permutation now reuses four physical combinational rounds.
   `pa=12` uses three compute cycles and `pb=8` uses two; the old 12-round
   register-to-register chain is removed.
2. Canonical hardware defaults are scaled for 200 MHz: CLINT divider 200,
   UART divider 1735 and boot clock 200 MHz. The CLINT prescaler width is
   derived from its divider.
3. The DMA source-address increment was corrected from an accidental 33-bit
   expression to exact 32-bit arithmetic. This removes an unnecessary width
   extension without changing normal address semantics.
4. UART boot baud and terminal-word comparisons now use explicit sized casts,
   removing synthesis/lint width ambiguity.
5. Existing cache pruning, 72-SRAM topology, hardware UART depth 64 and 32
   explicit SRAM-port `TLATNCAX2` gates remain part of the candidate.

## Remaining issues and ownership

### Must be decided by this Genus run

- Setup WNS/TNS at 5.000 ns and the new worst path.
- Confirmation that only four ASCON round instances remain after mapping.
- Area, cell count and design-rule impact relative to
  `h3_sram_port_icg_20261014_190326`.
- Confirmation of 72 SRAM macros, 32 SRAM-port ICGs and UART RX depth 64.
- Unresolved/empty module count and timing-lint coverage.

### Held for reset/physical-design phase

Static lint reports `fabric_rst_n` and `dma_rst_n` as mixed
synchronous/asynchronous reset nets. Both are formed by combining an external
reset with a clocked soft-reset request and are then used on asynchronous reset
pins. Functional regressions pass, but physical implementation must check
recovery/removal and reset-tree behavior. Do not redesign these resets in the
same experiment as the 200-MHz ASCON architecture change; isolate that as a
separate candidate after timing closure.

The UART AON ports still use the main clock/reset and wake outputs are not
connected into a true always-on controller. Therefore global/domain clock
gating remains disabled. The accepted clock-gating scope is only the local
SRAM-port ICG layer.

### Power-model limitation

The supplied SRAM Liberty views assign the same 100-mW leakage to every macro
capacity and max/min files are byte-identical. They are usable for mapping and
timing experiments, but absolute SRAM leakage and total-chip power are not
signoff-quality. Compare logic/clock dynamic power and energy/bit separately.

The signal-pin/geometry audit passes: max/min Liberty buses and directions
match all LEF signal pins and every expected pin has geometry. Two vendor
metadata fields are inconsistent with the real buses: `MEM2_512X32` declares
`memory().address_width=10` for a 9-bit address bus, while `MEM2_4096X32`
declares 10 for a 12-bit bus. The PDK files are left untouched; Genus and
Innovus import must confirm actual pin binding. See
`reports/H3_SRAM_PIN_GEOMETRY_AUDIT_20261015.md`.

## Required next sequence

1. User runs `h3_asic/scripts/run_genus_200mhz_iter4.tcl`.
2. Review all timing, hierarchy, macro/ICG, area and DRC reports before
   accepting the architecture.
3. If 5-ns timing passes, run Joules against that exact DB and the existing
   200-MHz active-DMA VCD. Do not apply the new VCD to a 100-MHz DB.
4. Compare dynamic energy/bit and throughput/W against the accepted 100-MHz
   SRAM-port-ICG reference.
5. Only then start Innovus placement/CTS/route and reset/gated-clock checks.

