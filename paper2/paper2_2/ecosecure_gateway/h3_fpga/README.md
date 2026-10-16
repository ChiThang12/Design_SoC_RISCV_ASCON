# EcoSecure Gateway FPGA: PYNQ-Z2

Internal RTL/package codename: `H3`.

Run from `paper2/paper2_2/ecosecure_gateway/` with Vivado on `PATH`:

```bash
H3_BUILD_JOBS=10 H3_TARGET=bringup_20 vivado -mode batch -source h3_fpga/scripts/build_pynq_z2.tcl
```

Before invoking Vivado, run the tool-independent preflight:

```bash
bash h3_fpga/scripts/preflight.sh
```

It rebuilds firmware, verifies the secure UART packet path, elaborates the
physical top using simulation-only Xilinx primitive stubs, and prints a host
request frame. It does not replace Vivado timing, power, or bitstream checks.

The script creates `h3_fpga/vivado_project/`, writes implementation reports to
`h3_fpga/reports/`, rejects negative setup/hold slack and DRC errors, and
copies the timing-clean bitstream plus the exact firmware/XDC inputs to:

```text
h3_fpga/reports/<run-id>/ecosecure_gateway_pynq_z2.bit
```

`H3_TARGET=bringup_20` is the accepted functional-board profile.
`H3_TARGET=bringup_625` is a conservative 62.5 MHz smoke-test profile.
`H3_TARGET=perf_100` remains the 100 MHz performance target. See
[BOARD_BRINGUP.md](BOARD_BRINGUP.md) for wiring, controls, and programming.

## Board Ports

| Function | PYNQ-Z2 pin | Connector/wiring |
| --- | --- | --- |
| 125 MHz clock | H16 | On-board oscillator |
| Sensor/MCU UART TX -> FPGA RX | W13 | PMOD JB pin 10, 3.3 V |
| FPGA TX -> laptop USB-UART RX | W18 | PMOD JA pin 9, 3.3 V |
| `busy`, `done`, `tag_fail`, `context_id` | W14, Y14, T11, T10 | PMOD JB pins 1-4 |
| lock, busy, done, tag-fail LEDs | R14, P14, N16, M14 | LD0-LD3 |
| SW0, SW1 | M20, M19 | run/reset arm, reserved |
| BTN0 | D19 | momentary reset |

All external devices must share ground with the PYNQ-Z2. The development
USB-UART adapter may connect its TX to W13 and RX to W18; in deployment W13 is
driven by a sensor/MCU aggregator and W18 is connected to the laptop/server.
Use 3.3 V TTL only, share GND, and leave adapter VCC disconnected.

`sensor_uart_rx` is asynchronous and the UART receiver synchronizes it. Do
not connect 5 V UART logic to either PMOD header.
