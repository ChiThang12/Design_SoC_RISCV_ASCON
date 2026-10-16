#------------------------------------------------------------------------------
# top.sdc
# Constraints for malware_cnn_accel_top
#
# Target clock: 100 MHz
# Clock period : 10.000 ns
# IO delay     : 25% period = 2.500 ns
# Technology   : 45 nm standard-cell library
#------------------------------------------------------------------------------

set DESIGN_NAME malware_cnn_accel_top
set CLK_PERIOD  10.000
set IO_DELAY    [expr {$CLK_PERIOD * 0.25}]

#------------------------------------------------------------------------------
# Clock
#------------------------------------------------------------------------------

create_clock -name clk -period $CLK_PERIOD [get_ports clk]

# Conservative generic clock margins for initial synthesis.
set_clock_uncertainty 0.100 [get_clocks clk]
set_clock_transition  0.100 [get_clocks clk]

#------------------------------------------------------------------------------
# Input and output interface timing
#
# All top-level non-clock inputs are synchronous to clk except rst_n, which is an
# asynchronous reset. Keep rst_n out of regular input delay constraints.
#------------------------------------------------------------------------------

set DATA_INPUTS [remove_from_collection [all_inputs] [get_ports {clk rst_n}]]
set DATA_OUTPUTS [all_outputs]

set_input_delay  -clock clk -max $IO_DELAY $DATA_INPUTS
set_input_delay  -clock clk -min 0.000     $DATA_INPUTS

set_output_delay -clock clk -max $IO_DELAY $DATA_OUTPUTS
set_output_delay -clock clk -min 0.000     $DATA_OUTPUTS

#------------------------------------------------------------------------------
# 45 nm drive/load assumptions
#
# BUFX4 exists in typical Nangate/GSCLib45-style libraries. If your .lib uses a
# different buffer naming convention, replace BUFX4 with an available buffer
# cell such as BUFX2/BUFX8.
#------------------------------------------------------------------------------

set_driving_cell -lib_cell BUFX4 -pin Y $DATA_INPUTS
set_driving_cell -lib_cell BUFX4 -pin Y [get_ports rst_n]

# Unit is the capacitance unit of the active .lib. 0.05 pF is a reasonable
# initial external load for synthesis; refine after integration/floorplan.
set_load 0.050 $DATA_OUTPUTS

#------------------------------------------------------------------------------
# False paths from RTL analysis
#
# rst_n is used only as an asynchronous active-low reset in always_ff blocks:
#   always_ff @(posedge clk or negedge rst_n)
# It is not a synchronous data signal, so reset assertion/deassertion should not
# be analyzed as a normal data path against clk.
#
# start/load_* are real synchronous inputs sampled by clk and must stay timed.
# busy/done/load_ready/logits/pred_class are real synchronous outputs and must
# stay timed. No other top-level false paths are justified from the current RTL.
#------------------------------------------------------------------------------

set_false_path -from [get_ports rst_n]

#------------------------------------------------------------------------------
# Optional design-rule style defaults for early synthesis.
#------------------------------------------------------------------------------

set_max_transition 0.500 [current_design]
set_max_fanout     32    [current_design]
