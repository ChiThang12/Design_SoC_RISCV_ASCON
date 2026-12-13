# Resume implementation from a completed Vivado synthesis run.
# This is deliberately separate from build_pynq_z2.tcl so an interrupted host
# terminal cannot discard a valid synth_1 checkpoint.
# Required environment: H3_PROJECT_DIR

if {![info exists ::env(H3_PROJECT_DIR)] || $::env(H3_PROJECT_DIR) eq ""} {
    error "H3_PROJECT_DIR is required"
}
set project_dir [file normalize $::env(H3_PROJECT_DIR)]
set project_file [file join $project_dir h3_ecosecure.xpr]
if {![file exists $project_file]} {
    error "Vivado project is missing: $project_file"
}

set build_jobs 12
if {[info exists ::env(H3_BUILD_JOBS)] && $::env(H3_BUILD_JOBS) ne ""} {
    set build_jobs [expr {int($::env(H3_BUILD_JOBS))}]
}
set_param general.maxThreads $build_jobs
open_project $project_file

set synth_status [get_property STATUS [get_runs synth_1]]
if {$synth_status ne "synth_design Complete!"} {
    error "synth_1 is not complete (status: $synth_status)"
}
puts "\[H3\] Resuming impl_1 from completed synth_1; jobs=$build_jobs"
launch_runs impl_1 -to_step write_bitstream -jobs $build_jobs
wait_on_run impl_1
set impl_status [get_property STATUS [get_runs impl_1]]
puts "\[H3\] impl_1 status: $impl_status"
if {$impl_status ne "write_bitstream Complete!"} {
    error "impl_1 did not complete successfully"
}
