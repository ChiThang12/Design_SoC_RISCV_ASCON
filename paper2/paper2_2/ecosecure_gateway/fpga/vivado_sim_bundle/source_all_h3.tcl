# Vivado Tcl launcher: create project, run synthesis smoke, then run XSim regression.
set h3_bundle_dir [file dirname [info script]]

source [file join $h3_bundle_dir script create_project_h3.tcl]
source [file join $h3_bundle_dir script run_synth_h3.tcl]
source [file join $h3_bundle_dir script run_xsim_h3_pre_fpga.tcl]
