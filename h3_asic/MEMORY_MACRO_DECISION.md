# H3 ASIC SRAM Macro Decision Record

Date: 2026-10-13  
Scope: `h3_soc_top`, the synthesis-only `ASIC_SRAM_MACRO` configuration, and
the VKU 45 nm collateral at `/home/thangdtc.23ce/synthesis_cnx_vku/LIBS`.

## Implemented mapping

The canonical RTL retains behavioral arrays unless `ASIC_SRAM_MACRO` is
defined. `scripts/run_syn.tcl` defines it for Genus and loads only the macro
Liberty/LEF views used below.

| Logical storage | ASIC implementation | Why |
|---|---|---|
| Decrypt `auth_stage` (1024 x 64) | 4 x `MEM2_1024X32` | Even/odd bank pairs sustain two 64-bit writes per ASCON result. |
| IMEM (16K x 32) | 2 replicated x (4 banks x 4 byte lanes) `MEM2_4096X32` | One copy serves CPU fetch and the other AXI burst reads; mirrored writes preserve both copies and byte strobes. |
| DMEM (16K x 32) | 4 banks x 4 byte lanes `MEM2_4096X32` | Preserves AXI `WSTRB` without read-modify-write or write backpressure. |
| I-cache data (256 x 32) | 4 byte-lane `MEM1_256X32` | Preserves whole-word refill interface. |
| D-cache data (256 x 32 logical words) | 5 replicated x 4 byte-lane `MEM1_256X32` | Preserves the CPU plus four eviction read views and byte stores. |
| Cache tags, FIFO storage | RTL flops/arrays | Small or protocol-sensitive; not included in this macro phase. |

The byte-lane organization intentionally uses only `Q[7:0]` of a 32-bit macro.
It is larger than a full-word macro plus RMW controller, but is the safe choice
for this phase because the PDK macro has no byte-write mask and H3 accepts
arbitrary AXI byte strobes.

## Evidence and verification

The reference `/home/windtc/synthesis_soc` mapped netlist already contains
`MEM1_256X32`, `MEM2_2048X32`, and `MEM2_4096X32` instances using the same
macro pin naming. H3 adds its own wrappers in `h3_core/rtl/h3_sram_macros.v`.

Run before a server synthesis:

```bash
h3_asic/scripts/run_asic_rtl_tests.sh
```

It executes pin-compatible simulation models for the macro cells and checks:

1. two-write auth-stage banking and synchronous read;
2. IMEM two-read-port replication, DMEM banking, and partial byte writes;
3. I-cache and D-cache data writes/readback including byte strobes;
4. whole-top elaboration with and without `ASIC_SRAM_MACRO`.

The models are verification aids only. Genus uses the server's characterized
Liberty/LEF views, not these models. A completed Genus run must still be
checked for macro instances in `outputs_synth/h3_soc_top.vg` and for timing
violations in `reports_synth`.

## ASIC program boot

`uart_boot_ctrl` is now part of the H3 RTL and is selected only by
`ASIC_SRAM_MACRO`. It drives the existing IMEM sideband and holds `cpu_rst_n`
low until all `IMEM_SIZE / 4` words have been received. The normal FPGA and
simulation configuration retains the prior `$readmemh` behavior.

The production protocol is raw UART 8N1 at `BOOT_BAUD_RATE` (default 115200):
send exactly `IMEM_SIZE / 4` 32-bit words, each as four little-endian bytes,
with no header or ACK. At the default 64 KiB IMEM this is 65,536 bytes and
takes about 5.7 seconds at 115200 baud. The host must pad a shorter firmware
image with NOP words (`0x00000013`) through the full 16K-word capacity.

The focused regression verifies the UART receiver, little-endian assembly,
sideband addresses/data, and `boot_done`; board-level UART transfer remains a
bring-up test after the ASIC/FPGA platform is available.
