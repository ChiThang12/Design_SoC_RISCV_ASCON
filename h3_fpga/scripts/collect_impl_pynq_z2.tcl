# Collect implementation evidence and publish an artifact only after all gates.
# Required environment: H3_PROJECT_DIR, H3_RUN_ID, H3_TARGET
foreach var {H3_PROJECT_DIR H3_RUN_ID H3_TARGET} {
    if {![info exists ::env($var)] || $::env($var) eq ""} {
        error "$var is required"
    }
}
set project_dir [file normalize $::env(H3_PROJECT_DIR)]
set run_id [string trim $::env(H3_RUN_ID)]
set target [string trim $::env(H3_TARGET)]
set script_dir [file normalize [file dirname [info script]]]
set h3_root [file normalize [file join $script_dir ../..]]
set reports_dir [file join $h3_root h3_fpga reports $run_id]
set firmware_hex [file join $h3_root h3_fw build h3_gateway.hex]

open_project [file join $project_dir h3_ecosecure.xpr]
set impl_status [get_property STATUS [get_runs impl_1]]
if {$impl_status ne "write_bitstream Complete!"} {
    error "impl_1 is not complete (status: $impl_status)"
}
file mkdir $reports_dir
open_run impl_1
report_utilization -hierarchical -file [file join $reports_dir utilization_impl.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $reports_dir timing_impl.rpt]
report_power -file [file join $reports_dir power_vectorless_impl.rpt]
report_clock_networks -file [file join $reports_dir clock_networks_impl.rpt]
report_drc -file [file join $reports_dir drc_impl.rpt]
set memory_control_drc_file [file join $reports_dir memory_control_drc.rpt]
report_drc -checks {REQP-1839 REQP-1840} -file $memory_control_drc_file
report_methodology -file [file join $reports_dir methodology_impl.rpt]
report_io -file [file join $reports_dir io_impl.rpt]
write_checkpoint -force [file join $reports_dir post_route.dcp]

set wns [get_property STATS.WNS [get_runs impl_1]]
set whs [get_property STATS.WHS [get_runs impl_1]]
set summary_fh [open [file join $reports_dir FPGA_GATE_SUMMARY.txt] w]
puts $summary_fh "target=$target"
puts $summary_fh "wns_ns=$wns"
puts $summary_fh "whs_ns=$whs"
puts $summary_fh "impl_status=$impl_status"
close $summary_fh
if {$wns < 0.0 || $whs < 0.0} {
    error "timing failed: WNS=$wns WHS=$whs"
}
set memory_control_drc_fh [open $memory_control_drc_file r]
set memory_control_drc_text [read $memory_control_drc_fh]
close $memory_control_drc_fh
if {[regexp {Violations found:[[:space:]]*[1-9][0-9]*} $memory_control_drc_text]} {
    error "inferred-BRAM async-control DRC remains"
}
set bitstream_file [file join $project_dir h3_ecosecure.runs impl_1 h3_pynq_z2_top.bit]
if {![file exists $bitstream_file]} { error "missing bitstream: $bitstream_file" }
file copy -force $bitstream_file [file join $reports_dir ecosecure_gateway_pynq_z2.bit]
if {[file exists $firmware_hex]} { file copy -force $firmware_hex [file join $reports_dir h3_gateway.hex] }
puts "\[H3\] GATE PASS target=$target WNS=$wns WHS=$whs"
