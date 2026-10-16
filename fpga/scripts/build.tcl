source [file join [file dirname [info script]] create_project.tcl]
set root [file normalize [file join [file dirname [info script]] ../..]]
set results [file join $root fpga results]
file mkdir $results

launch_runs synth_1 -jobs 4
wait_on_run synth_1
open_run synth_1
report_timing_summary -file [file join $results timing_synth.rpt]
report_utilization -file [file join $results utilization_synth.rpt]

launch_runs impl_1 -to_step write_bitstream -jobs 4
wait_on_run impl_1
open_run impl_1
report_timing_summary -file [file join $results timing_impl.rpt]
report_utilization -file [file join $results utilization_impl.rpt]
report_power -file [file join $results power_impl.rpt]
file copy -force [get_property DIRECTORY [get_runs impl_1]]/top_pynq_z2.bit [file join $results top_pynq_z2.bit]
