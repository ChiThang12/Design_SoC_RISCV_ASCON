# ####################################################################

#  Created by Genus(TM) Synthesis Solution 23.10-p004_1 on Sat Oct 17 08:54:01 +07 2026

# ####################################################################

set sdc_version 2.0

set_units -capacitance 1000fF
set_units -time 1000ps

# Set the current design
current_design h3_soc_top

create_clock -name "clk" -period 4.0 -waveform {0.0 2.0} [get_ports clk]
set_clock_transition 0.1 [get_clocks clk]
set_load -pin_load 0.05 [get_ports uart_tx]
set_load -pin_load 0.05 [get_ports ascon_busy_o]
set_load -pin_load 0.05 [get_ports ascon_done_o]
set_load -pin_load 0.05 [get_ports tag_fail_o]
set_load -pin_load 0.05 [get_ports ascon_context_id_o]
set_load -pin_load 0.05 [get_ports cpu_wfi_o]
set_load -pin_load 0.05 [get_ports uart_active_o]
set_load -pin_load 0.05 [get_ports aon_wake_req_o]
set_load -pin_load 0.05 [get_ports aon_wake_ack_o]
set_load -pin_load 0.05 [get_ports aon_wake_pending_o]
set_load -pin_load 0.05 [get_ports aon_reset_released_o]
set_load -pin_load 0.05 [get_ports cpu_gate_request_o]
set_load -pin_load 0.05 [get_ports cpu_clock_enabled_o]
set_false_path -from [list \
  [get_ports por_n]  \
  [get_ports ext_rst_n] ]
set_clock_gating_check -setup 0.0 
set_clock_gating_check -hold 0.05 -setup 0.1 [get_clocks clk]
set_input_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports uart_rx]
set_input_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports uart_rx]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports uart_tx]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports ascon_busy_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports ascon_done_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports tag_fail_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports ascon_context_id_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports cpu_wfi_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports uart_active_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports aon_wake_req_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports aon_wake_ack_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports aon_wake_pending_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports aon_reset_released_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports cpu_gate_request_o]
set_output_delay -clock [get_clocks clk] -add_delay -max 0.5 [get_ports cpu_clock_enabled_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports uart_tx]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports ascon_busy_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports ascon_done_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports tag_fail_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports ascon_context_id_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports cpu_wfi_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports uart_active_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports aon_wake_req_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports aon_wake_ack_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports aon_wake_pending_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports aon_reset_released_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports cpu_gate_request_o]
set_output_delay -clock [get_clocks clk] -add_delay -min 0.0 [get_ports cpu_clock_enabled_o]
set_max_fanout 32.000 [current_design]
set_max_transition 0.5 [current_design]
set_driving_cell -lib_cell BUFX4 -library slow_vdd1v2 -pin "Y" [get_ports uart_rx]
set_dont_touch_network [get_ports clk]
set_clock_uncertainty -setup 0.1 [get_clocks clk]
set_clock_uncertainty -hold 0.1 [get_clocks clk]
