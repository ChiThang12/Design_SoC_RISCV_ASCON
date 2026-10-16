# FPGA Bring-up Report: Debounced SW0/BTN0

Date: 2026-10-12  
Target: PYNQ-Z2, `xc7z020clg400-1`, Vivado 2021.2  
Profile: `bringup_20`, 20 MHz system clock  
Build parallelism: 14 requested jobs; Vivado router used up to 8 CPUs internally

## Result

- Synthesis: PASS, 0 errors, 0 critical warnings.
- Implementation and routing: PASS, all nets routed.
- Bitstream generation: PASS.
- Timing signoff: PASS.
  - WNS: `+8.079 ns`
  - TNS: `0.000 ns`
  - WHS: `+0.044 ns`
  - THS: `0.000 ns`
- Vectorless post-route power estimate: `0.668 W`.
- DRC: 0 errors, 38 warnings.
- Routed utilization: 30,078 LUTs, 20,457 FFs, 16 RAMB36, 4 DSP.

## RTL change in this build

`SW0` and `BTN0` now use two-flop synchronization followed by a 20 ms debounce at
the 20 MHz bring-up clock. The debounced `SW0` drives the run/reset decision and
LED0. This prevents one mechanical switch transition from creating multiple
reset/boot events and repeated `HELLO KAT PASS` banners.

The ASCON context-latch fix is included as well: the selected context remains
stable through the final data/tag/done boundary.

## Known warnings

The 38 DRC warnings are non-fatal but should remain documented:

- asynchronous reset/control signals drive some BRAM address/control paths;
- CPU DSP multipliers are not input/output pipelined;
- the standalone RTL top does not instantiate the Zynq PS7 block (`ZPS7-1`).

These warnings do not prevent this PYNQ-Z2 PL-only bring-up bitstream from being
generated, but they must not be presented as a clean ASIC signoff.

The vectorless power report also warns that reset activity can make the estimate
inaccurate. Treat `0.668 W` as a Vivado estimate, not a board power measurement.

## Windows artifacts

Bitstream:

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\reports\fpga_bringup_20261012_20mhz_debounce_14jobs\ecosecure_gateway_pynq_z2.bit`

Vivado project:

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\vivado_project_bringup20_debounce_14jobs\h3_ecosecure.xpr`

## Board test procedure

1. Close any host script that has COM6 open.
2. Open a fresh PuTTY session on COM6 at 115200 8N1, or clear the old terminal.
3. Set `SW0=0` for at least 2 seconds, then set `SW0=1` once.
4. Wait for exactly one `HELLO KAT PASS` after the boot banner.
5. Run stream 0:

   `py -3 h3_host\gateway_client.py --port COM6 --stream 0 --timeout 5`

6. After each timeout or failed transaction, reset with `SW0=0`, wait 2 seconds,
   then return `SW0=1` before trying the next stream.
7. Validate context 1 with stream 3:

   `py -3 h3_host\gateway_client.py --port COM6 --stream 3 --timeout 30`

Expected stream 0 result:

- ciphertext: `c8e3fece044ce5cac3c8521118b7829b`
- tag: `97ccde364201c1fc0291d9591d27eca0`

Expected stream 3 result:

- ciphertext: `30934dcea85ce29f67d066d5a1f9b243`
- tag: `f06dc8c44663bfa36370037d5c185a71`

Physical UART/context validation is still pending; the build itself does not
prove that the board test passes.
