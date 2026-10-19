# H3 250-MHz CPU-only ICG candidate constraints.
# Root clock stays at 4.000 ns. clk_cpu is a latch-ICG generated clock with
# the same period; fabric/ASCON/DMA/UART remain on clk.

set H3_CLK_PERIOD_NS 4.000
set H3_IO_DELAY_NS    0.500
set H3_CLK_UNCERT_NS  0.100

create_clock -name clk -period $H3_CLK_PERIOD_NS [get_ports clk]
set_clock_uncertainty $H3_CLK_UNCERT_NS [get_clocks clk]
set_clock_transition  0.100 [get_clocks clk]

# TLATNTSCAX2 hierarchy is explicit RTL, not inferred gating. Constrain the
# output pin so CPU sequential paths are analyzed on their actual gated clock.
set H3_CPU_ICG_OUT [get_pins -quiet u_aon_clock_reset_ctrl/u_cpu_icg/u_icg/ECK]
if {[sizeof_collection $H3_CPU_ICG_OUT] == 0} {
    error "H3 CPU ICG output pin not found; ENABLE_CPU_WFI_ICG RTL was not elaborated"
}
create_generated_clock -name clk_cpu -source [get_ports clk] \
    -master_clock clk -divide_by 1 $H3_CPU_ICG_OUT
set_clock_uncertainty $H3_CLK_UNCERT_NS [get_clocks clk_cpu]
set_clock_transition  0.100 [get_clocks clk_cpu]

# Check enable timing around the active clock edge. Scan enable remains an
# explicit DFT input at the ICG cell; functional synthesis ties it low.
set_clock_gating_check -setup 0.100 -hold 0.050 [get_clocks clk]

set H3_DATA_INPUTS [remove_from_collection [all_inputs] \
                    [get_ports {clk por_n ext_rst_n}]]
set H3_DATA_OUTPUTS [all_outputs]
set_input_delay -clock clk -max $H3_IO_DELAY_NS $H3_DATA_INPUTS
set_input_delay -clock clk -min 0.000 $H3_DATA_INPUTS
set_output_delay -clock clk -max $H3_IO_DELAY_NS $H3_DATA_OUTPUTS
set_output_delay -clock clk -min 0.000 $H3_DATA_OUTPUTS
set_false_path -from [get_ports {por_n ext_rst_n}]
set_driving_cell -lib_cell BUFX4 -pin Y $H3_DATA_INPUTS
set_load 0.050 $H3_DATA_OUTPUTS
set_max_transition 0.500 [current_design]
set_max_fanout 32 [current_design]
set_dont_touch_network [get_ports clk]
