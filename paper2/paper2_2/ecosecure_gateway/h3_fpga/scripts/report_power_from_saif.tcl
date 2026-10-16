# Workload-derived FPGA power estimate from a routed checkpoint and SAIF.
# This is not a board-current measurement. The simulation hierarchy must map
# to H3_ACTIVITY_SCOPE; generate SAIF from the same post-route design.
#
# Required environment variables:
#   H3_DCP=<post_route.dcp>
#   H3_SAIF=<workload.saif>
# Optional:
#   H3_POWER_REPORT_DIR=<directory, default alongside DCP>
#   H3_ACTIVITY_SCOPE=<implemented instance, default h3_pynq_z2_top/u_soc>

foreach required_var {H3_DCP H3_SAIF} {
    if {![info exists ::env($required_var)] || [string trim $::env($required_var)] eq ""} {
        error "\[H3\] $required_var must name a routed checkpoint/activity file"
    }
}

set dcp_file [file normalize [string trim $::env(H3_DCP)]]
set saif_file [file normalize [string trim $::env(H3_SAIF)]]
if {![file exists $dcp_file]} {
    error "\[H3\] Routed checkpoint does not exist: $dcp_file"
}
if {![file exists $saif_file]} {
    error "\[H3\] SAIF activity file does not exist: $saif_file"
}

set report_dir [file dirname $dcp_file]
if {[info exists ::env(H3_POWER_REPORT_DIR)] && [string trim $::env(H3_POWER_REPORT_DIR)] ne ""} {
    set report_dir [file normalize [string trim $::env(H3_POWER_REPORT_DIR)]]
}
set activity_scope h3_pynq_z2_top/u_soc
if {[info exists ::env(H3_ACTIVITY_SCOPE)] && [string trim $::env(H3_ACTIVITY_SCOPE)] ne ""} {
    set activity_scope [string trim $::env(H3_ACTIVITY_SCOPE)]
}
file mkdir $report_dir

open_checkpoint $dcp_file
read_saif -input $saif_file -instance $activity_scope
report_power -hierarchical -file [file join $report_dir power_saif_impl.rpt]
report_power -file [file join $report_dir power_saif_summary.rpt]

set manifest [open [file join $report_dir POWER_SAIF_PROVENANCE.txt] w]
puts $manifest "vivado_version=[version -short]"
puts $manifest "checkpoint=$dcp_file"
puts $manifest "saif=$saif_file"
puts $manifest "activity_scope=$activity_scope"
puts $manifest "method=post-route checkpoint plus workload-derived SAIF"
puts $manifest "claim_boundary=FPGA implementation estimate; not external board power"
close $manifest

puts "\[H3\] Wrote [file join $report_dir power_saif_impl.rpt]"
puts "\[H3\] Wrote [file join $report_dir POWER_SAIF_PROVENANCE.txt]"
