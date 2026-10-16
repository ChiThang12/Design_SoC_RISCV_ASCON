# Batch implementation and vectorless-power estimate for EcoSecure Gateway.
# The result is an FPGA implementation estimate, not a board-current result.
#
# Optional environment overrides:
#   H3_BUILD_JOBS=10
#   H3_RUN_ID=fpga_eval_YYYYMMDD_HHMMSS
#   H3_TARGET=perf_100|bringup_75|bringup_625|bringup_25|bringup_20
#   H3_PROJECT_DIR=<alternate Vivado project directory>

set script_dir [file normalize [file dirname [info script]]]
set h3_root [file normalize [file join $script_dir ../..]]
set project_dir [file join $h3_root h3_fpga vivado_project]
if {[info exists ::env(H3_PROJECT_DIR)] && $::env(H3_PROJECT_DIR) ne ""} {
    set project_dir [file normalize [string trim $::env(H3_PROJECT_DIR)]]
}
set reports_root [file join $h3_root h3_fpga reports]
set filelist [file join $h3_root h3_core filelists h3_core_rtl.f]
set target perf_100
if {[info exists ::env(H3_TARGET)] && $::env(H3_TARGET) ne ""} {
    set target [string trim $::env(H3_TARGET)]
}
if {$target eq "perf_100"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=8.0 CLKOUT0_DIVIDE_F=10.0 MTIME_TICK_DIV=100 UART_BAUD_DIV=867]
} elseif {$target eq "bringup_75"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_75mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=10.0 MTIME_TICK_DIV=75 UART_BAUD_DIV=651]
} elseif {$target eq "bringup_625"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_62_5mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=12.0 MTIME_TICK_DIV=62 UART_BAUD_DIV=528]
} elseif {$target eq "bringup_25"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_25mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=30.0 MTIME_TICK_DIV=25 UART_BAUD_DIV=217]
} elseif {$target eq "bringup_20"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_20mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=37.5 MTIME_TICK_DIV=20 UART_BAUD_DIV=174]
} else {
    error "H3_TARGET must be perf_100, bringup_75, bringup_625, bringup_25, or bringup_20; got '$target'"
}
set top_file [file join $h3_root h3_fpga rtl h3_pynq_z2_top.v]
set firmware_hex [file join $h3_root h3_fw build h3_gateway.hex]

set build_jobs 12
if {[info exists ::env(H3_BUILD_JOBS)] && $::env(H3_BUILD_JOBS) ne ""} {
    set build_jobs $::env(H3_BUILD_JOBS)
}
if {![string is integer -strict $build_jobs] || $build_jobs < 1} {
    error "H3_BUILD_JOBS must be a positive integer; got '$build_jobs'"
}

set run_id [clock format [clock seconds] -format "fpga_eval_%Y%m%d_%H%M%S"]
if {[info exists ::env(H3_RUN_ID)] && $::env(H3_RUN_ID) ne ""} {
    set run_id $::env(H3_RUN_ID)
}
set run_id [string trim $run_id]
set reports_dir [file join $reports_root $run_id]

# Environment values are Tcl strings on Windows. Convert explicitly so Vivado
# 2021.2 receives an integer while launch_runs still uses the requested jobs.
set tool_threads [expr {int($build_jobs)}]
set_param general.maxThreads $tool_threads
file mkdir $reports_dir
puts "\[EcoSecure\] Run ID: $run_id"
puts "\[EcoSecure\] Build jobs: $build_jobs"
puts "\[EcoSecure\] Target: $target"

# Keep the exact implementation inputs beside the reports. This is evidence
# for a specific artifact, not a substitute for board verification.
set provenance_file [open [file join $reports_dir BUILD_PROVENANCE.txt] w]
puts $provenance_file "run_id=$run_id"
puts $provenance_file "target=$target"
puts $provenance_file "vivado_version=[version -short]"
puts $provenance_file "filelist=$filelist"
puts $provenance_file "top_file=$top_file"
puts $provenance_file "xdc_file=$xdc_file"
puts $provenance_file "firmware_hex=$firmware_hex"
puts $provenance_file "clock_generics=$clock_generics"
set provenance_fh [open $filelist r]
while {[gets $provenance_fh source_line] >= 0} {
    set source_line [string trim $source_line]
    if {$source_line ne "" && ![string match "#*" $source_line]} {
        set source_file [file join $h3_root $source_line]
        if {![file exists $source_file]} {
            close $provenance_fh
            close $provenance_file
            error "\[H3\] RTL file listed but missing: $source_file"
        }
        puts $provenance_file [format "rtl=%s | bytes=%d | mtime=%d" \
            $source_file [file size $source_file] [file mtime $source_file]]
    }
}
close $provenance_fh
close $provenance_file
create_project -force h3_ecosecure $project_dir -part xc7z020clg400-1

set fh [open $filelist r]
while {[gets $fh line] >= 0} {
    set line [string trim $line]
    if {$line ne "" && ![string match "#*" $line]} {
        add_files -norecurse [file join $h3_root $line]
    }
}
close $fh

add_files -norecurse $top_file
add_files -fileset constrs_1 -norecurse $xdc_file
set_property top h3_pynq_z2_top [current_fileset]
if {[file exists $firmware_hex]} {
    # Quotes preserve an absolute path containing spaces through Vivado's
    # generic parser (for example, this repository's workspace path).
    set firmware_generic [format {IMEM_INIT_FILE="%s"} $firmware_hex]
    set_property generic [concat [list $firmware_generic] $clock_generics] [current_fileset]
    puts "\[H3\] BRAM firmware: $firmware_hex"
} else {
    puts "\[H3\] WARNING: no firmware hex found; IMEM will contain NOPs"
}
set_property target_language Verilog [current_project]
set_property simulator_language Verilog [current_project]
update_compile_order -fileset sources_1

launch_runs synth_1 -jobs $build_jobs
wait_on_run synth_1
open_run synth_1
report_utilization -hierarchical -file [file join $reports_dir utilization_synth.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $reports_dir timing_synth.rpt]
report_io -file [file join $reports_dir io_synth.rpt]

launch_runs impl_1 -to_step write_bitstream -jobs $build_jobs
wait_on_run impl_1
open_run impl_1
report_utilization -hierarchical -file [file join $reports_dir utilization_impl.rpt]
report_timing_summary -delay_type min_max -report_unconstrained -file [file join $reports_dir timing_impl.rpt]
# No SAIF/VCD is available in this run. This report must be presented as a
# vectorless estimate, never as measured board power or workload power.
report_power -file [file join $reports_dir power_vectorless_impl.rpt]
report_clock_networks -file [file join $reports_dir clock_networks_impl.rpt]
report_drc -file [file join $reports_dir drc_impl.rpt]
report_methodology -file [file join $reports_dir methodology_impl.rpt]
report_io -file [file join $reports_dir io_impl.rpt]
write_checkpoint -force [file join $reports_dir post_route.dcp]

set wns [get_property STATS.WNS [get_runs impl_1]]
if {$wns < 0.0} {
    error "\[H3\] Timing failed for target '$target': WNS=$wns ns. Do not use this bitstream."
}
set whs [get_property STATS.WHS [get_runs impl_1]]
if {$whs < 0.0} {
    error "\[H3\] Hold timing failed for target '$target': WHS=$whs ns. Do not use this bitstream."
}

set drc_errors [get_drc_violations -quiet -of_objects [get_drc_checks -quiet -filter {SEVERITY == Error}]]
if {[llength $drc_errors] != 0} {
    error "\[H3\] DRC failed for target '$target': [llength $drc_errors] error violation(s). Do not use this bitstream."
}

set bitstream_file [file join $project_dir h3_ecosecure.runs impl_1 h3_pynq_z2_top.bit]
if {![file exists $bitstream_file]} {
    error "\[H3\] Expected bitstream is missing: $bitstream_file"
}
file copy -force $bitstream_file [file join $reports_dir ecosecure_gateway_pynq_z2.bit]
if {[file exists $firmware_hex]} {
    file copy -force $firmware_hex [file join $reports_dir h3_gateway.hex]
}
file copy -force $xdc_file [file join $reports_dir pynq_z2_h3_gateway.xdc]
puts "\[EcoSecure\] Bitstream: [file join $reports_dir ecosecure_gateway_pynq_z2.bit]"
puts "\[EcoSecure\] Provenance: [file join $reports_dir BUILD_PROVENANCE.txt]"
puts "\[EcoSecure\] Reports: $reports_dir"
