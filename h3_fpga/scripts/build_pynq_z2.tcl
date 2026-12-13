# Batch implementation and vectorless-power estimate for EcoSecure Gateway.
# The result is an FPGA implementation estimate, not a board-current result.
#
# Optional environment overrides:
#   H3_BUILD_JOBS=10
#   H3_RUN_ID=fpga_eval_YYYYMMDD_HHMMSS
#   H3_TARGET=perf_100|perf_125|perf_130|perf_150|perf_166|perf_200|bringup_75|bringup_625|bringup_25|bringup_20
#   H3_PROJECT_DIR=<alternate Vivado project directory>
#   H3_CPU_ICG_ENABLE=0|1 (default 1, canonical ASIC Stage-B behaviour)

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
    # The original 4-round ASIC-equivalent profile misses timing on xc7z020-1.
    # Two iterative rounds/cycle retains the cipher/protocol and provides a
    # timing-clean 100 MHz FPGA release configuration.
    set clock_generics [list CLKFBOUT_MULT_F=8.0 CLKOUT0_DIVIDE_F=10.0 MTIME_TICK_DIV=100 UART_BAUD_DIV=867 ASCON_ROUNDS_PER_CYCLE=2]
    set generated_clock_spec {}
} elseif {$target eq "perf_125"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_highfreq.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=8.0 CLKOUT0_DIVIDE_F=8.0 MTIME_TICK_DIV=125 UART_BAUD_DIV=1084 ASCON_ROUNDS_PER_CYCLE=2]
    set generated_clock_spec [list h3_clk_125mhz 1 1]
} elseif {$target eq "perf_130"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_highfreq.xdc]
    # 125 MHz input * 26 / 5 / 5 = 130 MHz, VCO = 650 MHz.
    set clock_generics [list CLKFBOUT_MULT_F=26.0 CLKOUT0_DIVIDE_F=5.0 MTIME_TICK_DIV=130 UART_BAUD_DIV=1128 ASCON_ROUNDS_PER_CYCLE=1]
    set generated_clock_spec [list h3_clk_130mhz 26 25]
} elseif {$target eq "perf_150"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_highfreq.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=5.0 MTIME_TICK_DIV=150 UART_BAUD_DIV=1301 ASCON_ROUNDS_PER_CYCLE=1]
    set generated_clock_spec [list h3_clk_150mhz 6 5]
} elseif {$target eq "perf_166"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_highfreq.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=8.0 CLKOUT0_DIVIDE_F=6.0 MTIME_TICK_DIV=167 UART_BAUD_DIV=1446 ASCON_ROUNDS_PER_CYCLE=1]
    set generated_clock_spec [list h3_clk_166_667mhz 4 3]
} elseif {$target eq "perf_200"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_highfreq.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=8.0 CLKOUT0_DIVIDE_F=5.0 MTIME_TICK_DIV=200 UART_BAUD_DIV=1735 ASCON_ROUNDS_PER_CYCLE=1]
    set generated_clock_spec [list h3_clk_200mhz 8 5]
} elseif {$target eq "bringup_75"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_75mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=10.0 MTIME_TICK_DIV=75 UART_BAUD_DIV=651 ASCON_ROUNDS_PER_CYCLE=4]
    set generated_clock_spec {}
} elseif {$target eq "bringup_625"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_62_5mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=12.0 MTIME_TICK_DIV=62 UART_BAUD_DIV=528 ASCON_ROUNDS_PER_CYCLE=4]
    set generated_clock_spec {}
} elseif {$target eq "bringup_25"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_25mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=30.0 MTIME_TICK_DIV=25 UART_BAUD_DIV=217 ASCON_ROUNDS_PER_CYCLE=4]
    set generated_clock_spec {}
} elseif {$target eq "bringup_20"} {
    set xdc_file [file join $h3_root h3_fpga constraints pynq_z2_h3_gateway_20mhz.xdc]
    set clock_generics [list CLKFBOUT_MULT_F=6.0 CLKOUT0_DIVIDE_F=37.5 MTIME_TICK_DIV=20 UART_BAUD_DIV=174 ASCON_ROUNDS_PER_CYCLE=4]
    set generated_clock_spec {}
} else {
    error "unsupported H3_TARGET '$target'"
}
set top_file [file join $h3_root h3_fpga rtl h3_pynq_z2_top.v]
set firmware_hex [file join $h3_root h3_fw build h3_gateway.hex]
set cpu_icg_enable 1
if {[info exists ::env(H3_CPU_ICG_ENABLE)] && $::env(H3_CPU_ICG_ENABLE) ne ""} {
    set cpu_icg_enable [string trim $::env(H3_CPU_ICG_ENABLE)]
}
if {$cpu_icg_enable ni {0 1}} {
    error "H3_CPU_ICG_ENABLE must be 0 or 1; got '$cpu_icg_enable'"
}
set impl_explore 0
if {[info exists ::env(H3_IMPL_EXPLORE)] && $::env(H3_IMPL_EXPLORE) ne ""} {
    set impl_explore [string trim $::env(H3_IMPL_EXPLORE)]
}
if {$impl_explore ni {0 1}} {
    error "H3_IMPL_EXPLORE must be 0 or 1; got '$impl_explore'"
}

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
puts "\[EcoSecure\] CPU WFI ICG: $cpu_icg_enable"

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
puts $provenance_file "ascon_rounds_per_cycle=[lindex [split [lsearch -inline $clock_generics ASCON_ROUNDS_PER_CYCLE=*] =] 1]"
puts $provenance_file "cpu_wfi_icg=$cpu_icg_enable"
puts $provenance_file "icg_implementation=portable_latch_model_non_ASIC_SRAM_MACRO"
puts $provenance_file "asic_reference_run=h3_250mhz_cpu_icg_stageb_20261017_081231"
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
if {[llength $generated_clock_spec] != 0} {
    lassign $generated_clock_spec generated_clock_name generated_clock_mult generated_clock_div
    set generated_xdc [file join $project_dir h3_generated_clock.xdc]
    set generated_xdc_fh [open $generated_xdc w]
    puts $generated_xdc_fh [format \
        {create_generated_clock -name %s -source [get_ports {clk_125mhz}] -multiply_by %s -divide_by %s [get_pins {u_mmcm/CLKOUT0}]} \
        $generated_clock_name $generated_clock_mult $generated_clock_div]
    close $generated_xdc_fh
    add_files -fileset constrs_1 -norecurse $generated_xdc
}
set_property top h3_pynq_z2_top [current_fileset]
set generic_list $clock_generics
set icg_generic [format {ENABLE_CPU_WFI_ICG=%d} $cpu_icg_enable]
set generic_list [concat [list $icg_generic] $generic_list]
if {[file exists $firmware_hex]} {
    # Quotes preserve an absolute path containing spaces through Vivado's
    # generic parser (for example, this repository's workspace path).
    set firmware_generic [format {IMEM_INIT_FILE="%s"} $firmware_hex]
    set_property generic [concat [list $firmware_generic] $generic_list] [current_fileset]
    puts "\[H3\] BRAM firmware: $firmware_hex"
} else {
    puts "\[H3\] WARNING: no firmware hex found; IMEM will contain NOPs"
    set_property generic $generic_list [current_fileset]
}
set_property target_language Verilog [current_project]
set_property simulator_language Verilog [current_project]
# ASIC builds retain their macro/reset contracts.  The FPGA realization uses
# inferred RAMB/LUTRAM, so registers that directly drive a memory address use
# synchronous reset to satisfy Vivado's RAM async-control DRC checks.
set_property verilog_define {FPGA_SYNC_RESET} [current_fileset]
update_compile_order -fileset sources_1

launch_runs synth_1 -jobs $build_jobs
wait_on_run synth_1
open_run synth_1
report_utilization -hierarchical -file [file join $reports_dir utilization_synth.rpt]
report_timing_summary -delay_type max -report_unconstrained -file [file join $reports_dir timing_synth.rpt]
report_io -file [file join $reports_dir io_synth.rpt]

if {$impl_explore} {
    # A deterministic physical-optimization retry for near-zero slack.  It
    # changes only placement/routing effort, never timing constraints or RTL.
    set_property STEPS.PHYS_OPT_DESIGN.IS_ENABLED true [get_runs impl_1]
    set_property STEPS.PHYS_OPT_DESIGN.ARGS.DIRECTIVE Explore [get_runs impl_1]
    set_property STEPS.ROUTE_DESIGN.ARGS.DIRECTIVE Explore [get_runs impl_1]
}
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
set memory_control_drc_file [file join $reports_dir memory_control_drc.rpt]
report_drc -checks {REQP-1839 REQP-1840} -file $memory_control_drc_file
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
set memory_control_drc_fh [open $memory_control_drc_file r]
set memory_control_drc_text [read $memory_control_drc_fh]
close $memory_control_drc_fh
if {[regexp {Violations found:[[:space:]]*[1-9][0-9]*} $memory_control_drc_text]} {
    error "\[H3\] Inferred-BRAM async-control DRC remains for '$target'. Do not use this bitstream."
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
