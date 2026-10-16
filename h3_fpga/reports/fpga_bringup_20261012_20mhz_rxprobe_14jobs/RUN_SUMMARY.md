# FPGA Bring-up Report: UART RX Wiring Probe

Date: 2026-10-12  
Target: PYNQ-Z2 `xc7z020clg400-1`, Vivado 2021.2  
Profile: `bringup_20` at 20 MHz; 14 requested build jobs

## Artifact

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\reports\fpga_bringup_20261012_20mhz_rxprobe_14jobs\ecosecure_gateway_pynq_z2.bit`

This build retains always-on UART RX. SW1 no longer gates UART. Instead, with
`SW1=1`, LD3 is a 0.5-second pulse-stretch of a UART start bit observed at
`sensor_uart_rx` (W13 / PMOD JB pin 10). With `SW1=0`, LD3 retains its normal
sticky `tag_fail` meaning.

## Verification

- UART firmware packet regression: PASS.
- Physical top elaboration: PASS.
- Synthesis: 0 errors, 0 critical warnings.
- Bitstream generation: PASS.
- Post-route WNS: `+9.471 ns`; TNS: `0.000 ns`.
- Post-route WHS: `+0.029 ns`; THS: `0.000 ns`.
- Vectorless power estimate: `0.651 W`.
- DRC: 0 errors, 38 known warnings.

## Board decision test

1. Program this exact bitstream.
2. Set SW0 to 0 for two seconds, then set SW0 to 1 and confirm `HELLO KAT PASS`.
3. Close PuTTY. Set SW1 to 1.
4. Run `py -3 h3_host\gateway_client.py --port COM6 --stream 0 --timeout 5`.

Interpret LD3 while the command sends the frame:

- LD3 does **not** flash: adapter TX is not reaching W13. Check adapter TX to
  PMOD JB pin 10/W13 and common ground. The adapter RX wire to W18 can be
  correct while this separate TX-to-FPGA wire is absent or on the wrong header.
- LD3 flashes but the command times out: W13 sees the frame; investigate UART
  decoding/firmware handling next, without changing ASCON.
- LD3 flashes and a response arrives: set SW1 back to 0 for normal tag-fail
  indication and continue stream/context tests.
