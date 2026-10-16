# PYNQ-Z2 constraints for top pynq_z2_h3_top.
# H16 receives the 125 MHz board oscillator. The wrapper derives 100 MHz
# internally with an MMCM, for which Vivado creates the generated clock.

set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports {clk_125mhz}]
create_clock -name pynq_z2_clk_125mhz -period 8.000 [get_ports {clk_125mhz}]

# PMOD JA pin 9 (W18): FPGA UART TX -> USB-UART adapter RX
# PMOD JA pin 10 (W19): FPGA UART RX <- USB-UART adapter TX
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {uart_tx}]
set_property -dict { PACKAGE_PIN W19 IOSTANDARD LVCMOS33 } [get_ports {uart_rx}]

# UART RX is asynchronous to the fabric clock and is synchronized in uart_rx.
set_false_path -from [get_ports {uart_rx}]
