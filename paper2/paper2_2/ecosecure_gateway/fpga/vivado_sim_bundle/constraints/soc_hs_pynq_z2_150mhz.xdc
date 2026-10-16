# PYNQ-Z2 / Zynq-7020 constraints for the H3 physical wrapper.
# Top module: soc_hs
# Target clock: 150 MHz internal timing target on the 125 MHz board clock pin.

set_property -dict { PACKAGE_PIN H16 IOSTANDARD LVCMOS33 } [get_ports { clk_in }]
create_clock -name clk_150mhz -period 6.667 [get_ports { clk_in }]

# Simple board-control pins. Adjust these if your Vivado project uses
# different buttons/switches for POR and external reset.
set_property -dict { PACKAGE_PIN M20 IOSTANDARD LVCMOS33 } [get_ports { por_n }]
set_property -dict { PACKAGE_PIN M19 IOSTANDARD LVCMOS33 } [get_ports { ext_rst_n }]

# PMOD UART example pins. Adjust to your actual PYNQ-Z2 wiring.
set_property -dict { PACKAGE_PIN W19 IOSTANDARD LVCMOS33 } [get_ports { uart_tx }]
set_property -dict { PACKAGE_PIN W18 IOSTANDARD LVCMOS33 } [get_ports { uart_rx }]

# These are asynchronous board-level controls/data inputs in the current RTL.
# Keep them out of core setup/hold closure until dedicated synchronizers/IO
# timing budgets are added.
set_false_path -from [get_ports { por_n ext_rst_n uart_rx }]
set_false_path -to   [get_ports { uart_tx }]

# Stubbed physical wrapper ports. Pin them later only if you really route them.
set_false_path -from [get_ports -quiet { tck tms tdi spi_miso gpio[*] }]
set_false_path -to   [get_ports -quiet { tdo spi_sck spi_mosi spi_cs_n[*] gpio[*] wdt_rst_req }]
