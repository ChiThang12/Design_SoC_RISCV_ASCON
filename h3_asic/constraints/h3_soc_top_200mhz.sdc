# H3 200 MHz architecture-candidate constraints.
# IO assumptions match the accepted 100 MHz baseline so the experiment
# isolates clock period and the iterative ASCON permutation architecture.

set H3_CLK_PERIOD_NS 5.000
set H3_IO_DELAY_NS    0.500
set H3_CLK_UNCERT_NS  0.100

create_clock -name clk -period $H3_CLK_PERIOD_NS [get_ports clk]
set_clock_uncertainty $H3_CLK_UNCERT_NS [get_clocks clk]
set_clock_transition  0.100 [get_clocks clk]

set H3_DATA_INPUTS  [remove_from_collection [all_inputs] \
                     [get_ports {clk por_n ext_rst_n}]]
set H3_DATA_OUTPUTS [all_outputs]

set_input_delay  -clock clk -max $H3_IO_DELAY_NS $H3_DATA_INPUTS
set_input_delay  -clock clk -min 0.000           $H3_DATA_INPUTS
set_output_delay -clock clk -max $H3_IO_DELAY_NS $H3_DATA_OUTPUTS
set_output_delay -clock clk -min 0.000           $H3_DATA_OUTPUTS

set_false_path -from [get_ports {por_n ext_rst_n}]
set_driving_cell -lib_cell BUFX4 -pin Y $H3_DATA_INPUTS
set_load 0.050 $H3_DATA_OUTPUTS

set_max_transition 0.500 [current_design]
set_max_fanout     32    [current_design]
set_dont_touch_network [get_ports clk]
