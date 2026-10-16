# H3 RTL candidate: auth-stage 512-word macro mapping — 2026-10-14

## Evidence-driven hypothesis

Deep Joules identifies `u_auth_stage_sram` as `61.693 mW` internal power plus
`0.4 W` leakage. The current logical implementation has two 512-word banks,
but maps each 32-bit half-bank onto a `MEM2_1024X32`; half of every physical
macro is unused. The qualified PDK provides pin-compatible `MEM2_512X32`
max/min Liberty and LEF views.

## RTL implementation

- Added `h3_sram_1r1w_512x32`, using port 1 for write and port 2 for
  synchronous read.
- Replaced only the four auth-stage `MEM2_1024X32` instances with four
  `MEM2_512X32` instances.
- Preserved two independent interleaved banks, two 64-bit writes/cycle, one
  synchronous read/cycle, all addresses `0..1023`, and the 8 KiB fail-closed
  decrypt contract.
- Added a pin-compatible behavioral `MEM2_512X32` model only for ASIC-mode
  simulation. Production Genus uses PDK Liberty/LEF.

## Required gates before acceptance

1. Xcelium macro-mode auth-stage regression plus the previously passing
   behavioral full-SoC packet/decrypt regression. Full-SoC macro-mode boot is
   not a valid gate because the existing IMEM macro model does not load the
   firmware image and stalls at reset PC.
2. User-run Genus:

```csh
cd /home/thangdtc.23ce/ecosecure_gateway_h3_asic_20261013_201705
csh
source ~/.tool_setup.csh
genus -f h3_asic/scripts/run_genus_authstage_512.tcl
```

3. Compare macro count (`MEM2_1024X32` expected to fall from 4 to 0;
   `MEM2_512X32` expected to become 4), timing, area and fixed-window Joules
   against `h3_syn_20261013_202839`.
