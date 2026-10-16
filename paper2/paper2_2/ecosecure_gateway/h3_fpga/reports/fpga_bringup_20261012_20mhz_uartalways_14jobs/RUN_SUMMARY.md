# FPGA Bring-up Report: Always-On UART RX

Date: 2026-10-12  
Target: PYNQ-Z2 `xc7z020clg400-1`, Vivado 2021.2  
Profile: `bringup_20` (20 MHz)  
Build parallelism: 14 requested jobs; the Vivado router used up to 8 CPUs

## Fixed board failure

The former physical top wired the UART receive pin through SW1:

```verilog
wire uart_rx_armed = sw1_sync[1] ? sensor_uart_rx : 1'b1;
```

With `SW1=0`, the board could transmit `HELLO KAT PASS` but the input was forced
to the idle value. A laptop request therefore never reached the UART FIFO, the
firmware remained in `WFI`, and `gateway_client.py` timed out waiting for SOF.

This build removes that gate. `sensor_uart_rx` now connects directly to the SoC
UART after its normal internal synchronizer. SW1 is reserved and has no effect
on USB-UART traffic. SW0 remains the debounced run/reset control; BTN0 remains
the debounced momentary reset.

## Verification

- Firmware and UART packet regression: PASS.
  - Covers encrypt, context selection, tampered decrypt, power-mode, metrics,
    and CRC rejection.
- Physical top elaboration: PASS.
- Synthesis: PASS, 0 errors and 0 critical warnings.
- Implementation/bitstream: PASS.
- Post-route timing:
  - WNS: `+9.471 ns`
  - TNS: `0.000 ns`
  - WHS: `+0.029 ns`
  - THS: `0.000 ns`
- Vectorless power estimate: `0.651 W` (`0.536 W` dynamic, `0.115 W` static).
- DRC: 0 errors and 38 warnings.

The DRC warnings are the existing asynchronous BRAM-control, unpipelined DSP,
and PL-only/no-PS7 warnings. The power figure is a vectorless Vivado estimate,
not a measurement of board current.

## Windows artifact

Bitstream:

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\reports\fpga_bringup_20261012_20mhz_uartalways_14jobs\ecosecure_gateway_pynq_z2.bit`

Vivado project:

`D:\PRJ_SoC\fpga_soc_v2\h3_fpga\vivado_project_bringup20_uartalways_14jobs\h3_ecosecure.xpr`

## Required physical retest

1. Program this exact bitstream, not the prior `debounce` artifact.
2. Close PuTTY before using the Python client so COM6 is exclusively owned by
   the client.
3. Set `SW0=0` for two seconds, then set `SW0=1` once. SW1 may be either state.
4. In a fresh terminal, confirm one `HELLO KAT PASS`.
5. Close PuTTY and run:

   `py -3 h3_host\gateway_client.py --port COM6 --stream 0 --timeout 5`

Expected stream 0 response:

- ciphertext: `c8e3fece044ce5cac3c8521118b7829b`
- tag: `97ccde364201c1fc0291d9591d27eca0`

If this still times out after the always-on-RX bitstream is confirmed, the next
fault boundary is physical wiring: adapter TX must reach PMOD JB pin 10/W13,
adapter RX must reach PMOD JA pin 9/W18, and grounds must be common. At that
point use PMOD/ILA observation of UART RX and the UART FIFO/IRQ before changing
ASCON or firmware logic.
