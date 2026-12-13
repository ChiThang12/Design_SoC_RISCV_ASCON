# PYNQ-Z2 Board Bring-Up

This document defines the Phase 3 procedure for the accepted `bringup_20`
bitstream. It is a 20 MHz functional-correctness profile, not the final
performance/PPA configuration.

## Bitstream Contract

`h3_gateway.hex` is initialized into instruction BRAM while Vivado builds the
bitstream. USB-UART carries the boot banner and secure request/response frames;
it does **not** implement `LOAD/READ/RUN/CRC` firmware loading. Rebuild and
program a new bitstream to change firmware.

Every newly built run stores `BUILD_PROVENANCE.txt`, the exact
`h3_gateway.hex`, and the XDC beside its bitstream. Record the SHA-256 of the
copied bitstream before programming it; do not reuse a prior board result for
a different source manifest.

## Hardware And Wiring

Use a PYNQ-Z2 with its normal power/JTAG programming connection, one 3.3 V TTL
USB-UART adapter, and three jumper wires. Do not connect adapter VCC. Use only
GND and 3.3 V logic-level TX/RX; never use 5 V UART.

| USB-UART adapter | PYNQ-Z2 signal | FPGA pin | Connector |
| --- | --- | --- | --- |
| TX | `sensor_uart_rx` | W13 | PMOD JB pin 10 |
| RX | `host_uart_tx` | W18 | PMOD JA pin 9 |
| GND | GND | - | Any PMOD GND |

TX/RX are crossed. The adapter uses jumpers on both PMOD headers plus a common
ground.

## Controls And Outputs

| Board control/output | Meaning |
| --- | --- |
| SW0 = 0 | Hold the SoC in reset. |
| SW0 = 1 | Run firmware embedded in BRAM. |
| SW1 = 0 | LD3 reports sticky authentication/tag failure. |
| SW1 = 1 | LD3 is a 0.5 s pulse-stretch probe for start bits arriving at FPGA RX. It never gates USB-UART traffic. |
| BTN0 pressed | Synchronously reset the SoC while pressed. |
| LD0 | MMCM locked and SW0 has armed execution. |
| LD1 | ASCON busy. |
| LD2 | Stretched ASCON completion indication. |
| LD3 | Sticky authentication/tag failure. |
| PMOD JB pins 1-4 | `busy`, `done`, `tag_fail`, `context_id`. |

## Program And Run

1. Set SW0 to `0`. Wire the adapter and open a terminal at `115200`,
   `8-N-1`, no flow control.
2. In Vivado Hardware Manager, program the exact
   `ecosecure_gateway_pynq_z2.bit` from the accepted `bringup_20` report
   directory. JTAG configures the FPGA; it does not use USB-UART.
3. Set SW0 to `1`. LD0 should assert and the terminal should print
   `HELLO KAT PASS`, or a diagnostic `HELLO KAT FAIL R=... S=... C=... T=...`.
4. Accept the boot only when it prints exactly `HELLO KAT PASS`. For a failure,
   retain the complete diagnostic line before changing any wiring or RTL.
5. Send the secure UART request frame and check response CRC,
   ciphertext/tag, LD2, and PMOD `done`. Send a tampered decrypt request and
   check the tag-fail response plus LD3/PMOD `tag_fail`.

### WSL2 command to program the preserved baseline

The following command invokes the **Windows** Vivado Hardware Manager from
WSL2 and programs the existing board-verified UART-poll baseline. It is the
recommended first recovery check before testing a new bitstream:

```bash
bash h3_fpga/scripts/program_pynq_z2_windows.sh
```

To verify only the WSL2-to-Windows Vivado launcher (without opening Hardware
Manager or programming the FPGA), run:

```bash
H3_VIVADO_DRY_RUN=1 bash h3_fpga/scripts/program_pynq_z2_windows.sh
```

The script defaults to
`reports/fpga_bringup_20261012_20mhz_uartpoll_14jobs/ecosecure_gateway_pynq_z2.bit`.
To program a later artifact, explicitly name it:

```bash
H3_BITSTREAM="$PWD/h3_fpga/reports/<run-id>/ecosecure_gateway_pynq_z2.bit" \
bash h3_fpga/scripts/program_pynq_z2_windows.sh
```

The default target pattern is `xc7z020*`; if Vivado sees multiple matching FPGA
devices, pass the target pattern explicitly, for example
`H3_HW_DEVICE=xc7z020_1`. The script programs JTAG only; it does not
open or control the USB-UART serial port.

### Baseline serial check in PuTTY

1. Set `SW0=0` and `SW1=0` before programming.
2. Start PuTTY on the USB-UART adapter's Windows `COM` port with `115200`,
   `8 data bits`, `no parity`, `1 stop bit`, and `no flow control`.
3. Run the WSL2 programming command above and wait for `PROGRAM DONE`.
4. Move `SW0=1` once. `LD0` should light and PuTTY should show exactly one
   `HELLO KAT PASS` line.
5. Leave PuTTY open only for this banner check. Close it completely before
   running `gateway_client.py`, since two programs cannot own the same COM
   port.

For the preserved UART-poll image, keep `SW1=0`; it is not a WFI/power demo.
If there is no boot banner, set `SW0=0` for two seconds, then return it to
`SW0=1` once. Confirm common ground and the USB-UART wiring before changing
RTL or firmware.

For the current WFI source, then clear the power counters and run:

```bash
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --power-mode eco
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --clear-metrics
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --repeat 100 --inter-request-ms 100
python3 h3_host/gateway_client.py --port /dev/ttyUSB0 --metrics
```

All 100 requests must verify and the final ECO metrics must show nonzero idle
cycles. This establishes functional WFI wake behavior only; it is not an
energy claim without the measurement procedure in `MEASUREMENT_PLAN.md`.

## RX Wiring Probe

When a host request times out, set SW1 to `1` and send one request. LD3 must
flash for roughly 0.5 seconds. If it does not, the adapter TX signal is not
arriving at W13/PMOD JB pin 10: check TX-to-RX crossover and common ground. If
it does flash while the host still times out, the physical input reached the
FPGA and the next debug boundary is the UART decoder/firmware path.

## Acceptance Boundary

The preserved UART-poll 20 MHz run has `WNS=+6.150 ns`, `WHS=+0.014 ns`, and
has the board result recorded in its run summary. Vivado still reports asynchronous BRAM-control warnings
(`REQP-1839`) and the expected no-PS7 warning (`ZPS7-1`); record these as RTL
and platform-integration follow-up work. This closes only the functional board
gate. Final performance timing, SAIF/VCD power analysis, and physical
board-current measurement remain separate evidence.
