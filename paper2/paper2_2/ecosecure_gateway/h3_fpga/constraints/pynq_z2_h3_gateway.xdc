# H3 EcoSecure gateway, PYNQ-Z2, xc7z020clg400-1.
# All ports of h3_pynq_z2_top have a physical assignment.

# Board oscillator: 125 MHz.
set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports {clk_125mhz}]
create_clock -name pynq_z2_clk_125mhz -period 8.000 [get_ports {clk_125mhz}]
# MMCM: 125 MHz * 8 / 10 = 100 MHz fabric clock.
create_generated_clock -name h3_clk_100mhz -source [get_ports {clk_125mhz}] \
    -multiply_by 4 -divide_by 5 [get_pins {u_mmcm/CLKOUT0}]

# Sensor/MCU UART ingress: PMOD JB pin 10 (JB4_N, W13).
# Use 3.3 V UART only; sensor TX -> this pin, with a common ground.
set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports {sensor_uart_rx}]
set_property PULLUP true [get_ports {sensor_uart_rx}]

# Protected response to laptop/server: PMOD JA pin 9 (JA4_P, W18).
# FPGA TX -> USB-UART adapter RX, with a common ground.
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {host_uart_tx}]

# PYNQ-Z2 controls. SW0 is the run arm, SW1 gates UART RX, and BTN0 is a
# momentary reset. The remaining buttons are intentionally unused.
set_property -dict { PACKAGE_PIN M20 IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]
set_property -dict { PACKAGE_PIN M19 IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]
set_property -dict { PACKAGE_PIN D19 IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
set_property -dict { PACKAGE_PIN D20 IOSTANDARD LVCMOS33 } [get_ports {btn[1]}]
set_property -dict { PACKAGE_PIN L20 IOSTANDARD LVCMOS33 } [get_ports {btn[2]}]
set_property -dict { PACKAGE_PIN L19 IOSTANDARD LVCMOS33 } [get_ports {btn[3]}]

# Debug PMOD JB: busy, done, tag_fail, selected ASCON context.
set_property -dict { PACKAGE_PIN W14 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[0]}]
set_property -dict { PACKAGE_PIN Y14 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[1]}]
set_property -dict { PACKAGE_PIN T11 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[2]}]
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[3]}]

# Board LEDs: lock/heartbeat, ASCON busy, done, tag fail.
set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN N16 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]

# UART input is asynchronous and is synchronized inside uart_rx.
set_false_path -from [get_ports {sensor_uart_rx}]
set_false_path -from [get_ports {sw[*]}]
set_false_path -from [get_ports {btn[*]}]

# UART TX, LED, and PMOD debug signals terminate in asynchronous external
# equipment (USB-UART, LEDs, or a logic analyzer). They are not captured by
# a synchronous off-chip receiver in this design.
set_false_path -to [get_ports {host_uart_tx}]
set_false_path -to [get_ports {debug_pmod[*]}]
set_false_path -to [get_ports {led[*]}]
