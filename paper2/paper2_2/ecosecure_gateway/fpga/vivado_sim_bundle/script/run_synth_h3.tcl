# Run a non-project synthesis/elaboration smoke check for the H3 RTL bundle.
#
# Usage:
#   vivado -mode batch -source script/run_synth_h3.tcl
#
# Optional environment overrides:
#   H3_PART=xc7z020clg400-1
#   H3_TOP=pynq_z2_h3_top
#   H3_XDC=constraints/pynq_z2_h3_100mhz.xdc

source [file join [file dirname [info script]] common_h3_vivado.tcl]

set part_name   [h3_part]
set top_name    [h3_top]
set xdc_file    [h3_xdc]
set rtl_files   [h3_read_design_filelist]
set reports_dir [h3_reports_dir]

puts "\n\[H3\] Reading RTL files"
foreach rtl_file $rtl_files {
    read_verilog [list $rtl_file]
}
if {[file exists $xdc_file]} {
    puts "\n\[H3\] Reading XDC: $xdc_file"
    read_xdc [list $xdc_file]
}

puts "\n\[H3\] Synthesizing top=$top_name part=$part_name"
synth_design -top $top_name -part $part_name

check_timing -verbose                                              -file [file join $reports_dir h3_check_timing.rpt]
report_utilization                                                -file [file join $reports_dir h3_utilization_synth.rpt]
report_clocks                                                     -file [file join $reports_dir h3_clocks_synth.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -check_timing_verbose -max_paths 2000 -nworst 2000 -input_pins -routable_nets -file [file join $reports_dir h3_timing_summary_synth.rpt]
report_timing -delay_type max -sort_by slack -max_paths 5000 -nworst 5000 -slack_lesser_than 0 -file [file join $reports_dir h3_setup_violations_synth.rpt]
report_timing -delay_type min -sort_by slack -max_paths 5000 -nworst 5000 -slack_lesser_than 0 -file [file join $reports_dir h3_hold_violations_synth.rpt]
write_checkpoint -force [file join $reports_dir h3_synth.dcp]

puts "\n\[H3\] Synthesis smoke completed"
puts "\[H3\] Reports: $reports_dir"
