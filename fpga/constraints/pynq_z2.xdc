# PYNQ-Z2 implementation constraints.
# Clock timing is valid for synthesis/P&R.  Board pin PACKAGE_PIN assignments
# must be filled from the revision-specific PYNQ-Z2 master XDC before hardware
# programming; leaving them absent makes Vivado report unconstrained I/O.
create_clock -name clk_100mhz -period 10.000 [get_ports clk_100mhz]
set_property IOSTANDARD LVCMOS33 [get_ports {clk_100mhz reset_n uart_rx uart_tx}]
