# Functional ASCON board-bring-up profile for PYNQ-Z2.
# The fully implemented 12-round combinational permutation is constrained at 20 MHz.

set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports {clk_125mhz}]
create_clock -name pynq_z2_clk_125mhz -period 8.000 [get_ports {clk_125mhz}]
create_generated_clock -name h3_clk_20mhz -source [get_ports {clk_125mhz}] \
    -multiply_by 4 -divide_by 25 [get_pins {u_mmcm/CLKOUT0}]

set_property -dict { PACKAGE_PIN W13 IOSTANDARD LVCMOS33 } [get_ports {sensor_uart_rx}]
set_property PULLUP true [get_ports {sensor_uart_rx}]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports {host_uart_tx}]

set_property -dict { PACKAGE_PIN M20 IOSTANDARD LVCMOS33 } [get_ports {sw[0]}]
set_property -dict { PACKAGE_PIN M19 IOSTANDARD LVCMOS33 } [get_ports {sw[1]}]
set_property -dict { PACKAGE_PIN D19 IOSTANDARD LVCMOS33 } [get_ports {btn[0]}]
set_property -dict { PACKAGE_PIN D20 IOSTANDARD LVCMOS33 } [get_ports {btn[1]}]
set_property -dict { PACKAGE_PIN L20 IOSTANDARD LVCMOS33 } [get_ports {btn[2]}]
set_property -dict { PACKAGE_PIN L19 IOSTANDARD LVCMOS33 } [get_ports {btn[3]}]

set_property -dict { PACKAGE_PIN W14 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[0]}]
set_property -dict { PACKAGE_PIN Y14 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[1]}]
set_property -dict { PACKAGE_PIN T11 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[2]}]
set_property -dict { PACKAGE_PIN T10 IOSTANDARD LVCMOS33 } [get_ports {debug_pmod[3]}]

set_property -dict { PACKAGE_PIN R14 IOSTANDARD LVCMOS33 } [get_ports {led[0]}]
set_property -dict { PACKAGE_PIN P14 IOSTANDARD LVCMOS33 } [get_ports {led[1]}]
set_property -dict { PACKAGE_PIN N16 IOSTANDARD LVCMOS33 } [get_ports {led[2]}]
set_property -dict { PACKAGE_PIN M14 IOSTANDARD LVCMOS33 } [get_ports {led[3]}]

set_false_path -from [get_ports {sensor_uart_rx}]
set_false_path -from [get_ports {sw[*]}]
set_false_path -from [get_ports {btn[*]}]
set_false_path -to [get_ports {host_uart_tx}]
set_false_path -to [get_ports {debug_pmod[*]}]
set_false_path -to [get_ports {led[*]}]
