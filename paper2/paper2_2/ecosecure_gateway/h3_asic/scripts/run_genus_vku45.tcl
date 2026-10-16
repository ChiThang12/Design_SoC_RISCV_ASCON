# Genus baseline for the VKU 45 nm server methodology.
# Source h3_asic/config/h3_asic.env before launching Genus.

::legacy::set_attribute common_ui false
setDesignMode -process 45

set root $::env(H3_ROOT)
set work $::env(H3_ASIC_WORK)
set design $::env(H3_TOP)
if {[info exists ::env(H3_RUN_ID)] && $::env(H3_RUN_ID) ne ""} {
    set run_id $::env(H3_RUN_ID)
} else {
    set run_id "phase3_genus_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
}
set out [file join $work runs $run_id]
set reports [file join $out reports]
set logs [file join $out logs]
foreach d [list $out $reports $logs] { file mkdir $d }

set manifest [open [file join $out RUN_PROVENANCE.txt] w]
puts $manifest "run_id=$run_id"
puts $manifest "stage=Genus pre-layout synthesis"
puts $manifest "top=$design"
puts $manifest "clock_period_ns=$::env(H3_CLOCK_PERIOD_NS)"
puts $manifest "genus_local_cpus=$::env(H3_GENUS_LOCAL_CPUS)"
puts $manifest "max_pvt=$::env(H3_PVT_MAX)"
puts $manifest "max_voltage_v=$::env(H3_VOLTAGE_MAX)"
puts $manifest "min_pvt=$::env(H3_PVT_MIN)"
puts $manifest "min_voltage_v=$::env(H3_VOLTAGE_MIN)"
puts $manifest "memory_implementation=$::env(H3_MEMORY_IMPL)"
puts $manifest "lib_slow=$::env(H3_LIB_SLOW)"
puts $manifest "lib_fast=$::env(H3_LIB_FAST)"
puts $manifest "sdc=[file join $root h3_asic constraints h3_soc_top.sdc]"
puts $manifest "macro_decision=[file join $root h3_asic MEMORY_MACRO_DECISION.md]"
close $manifest

set_attribute init_lib_search_path [list $::env(H3_SAMPLE_ROOT)/LIBS]
set_attribute init_hdl_search_path [list $root]
set_attribute script_search_path [list [file join $root h3_asic scripts]]
set_attribute information_level 7
set_attr auto_ungroup none
set_multi_cpu_usage -local_cpu $::env(H3_GENUS_LOCAL_CPUS)

create_library_domain {max}
create_library_domain {min}
set max_libs [list $::env(H3_LIB_SLOW)]
set min_libs [list $::env(H3_LIB_FAST)]
set_attribute library $max_libs [find /libraries -library_domain max]
set_attribute library $min_libs [find /libraries -library_domain min]
set_attribute default true [find /libraries -library_domain max]
set_attribute lef_library [list $::env(H3_STD_LEF) $::env(H3_CELL_LEF)]
set_attribute qrc_tech_file $::env(H3_QRC_TECH)
set_attribute hdl_array_naming_style %s\[%d\]
set_attribute hdl_track_filename_row_col true

# SYNTHESIS removes simulation-only initialization/assertions. Memory mapping
# is controlled by this ASIC flow, never by FPGA synthesis attributes.
puts "H3_STAGE_BEGIN read_hdl"; flush stdout
read_hdl -sv -define SYNTHESIS -f [file join $root h3_core filelists h3_core_rtl.f]
puts "H3_STAGE_DONE read_hdl"; flush stdout
puts "H3_STAGE_BEGIN elaborate"; flush stdout
elaborate $design
puts "H3_STAGE_DONE elaborate"; flush stdout
puts "H3_STAGE_BEGIN check_design"; flush stdout
check_design -unresolved > [file join $reports check_design.rpt]
puts "H3_STAGE_DONE check_design"; flush stdout
puts "H3_STAGE_BEGIN read_sdc"; flush stdout
read_sdc [file join $root h3_asic constraints h3_soc_top.sdc]
puts "H3_STAGE_DONE read_sdc"; flush stdout
puts "H3_STAGE_BEGIN timing_lint"; flush stdout
report timing -lint > [file join $reports timing_lint.rpt]
puts "H3_STAGE_DONE timing_lint"; flush stdout

set_attribute syn_generic_effort medium
puts "H3_STAGE_BEGIN syn_generic"; flush stdout
syn_generic
puts "H3_STAGE_DONE syn_generic"; flush stdout
write_snapshot -outdir $reports -tag generic
report_summary -outdir $reports

set_attribute syn_map_effort high
puts "H3_STAGE_BEGIN syn_map"; flush stdout
syn_map
puts "H3_STAGE_DONE syn_map"; flush stdout
set_attribute syn_opt_effort high
puts "H3_STAGE_BEGIN syn_opt"; flush stdout
syn_opt
puts "H3_STAGE_DONE syn_opt"; flush stdout
write_snapshot -outdir $reports -tag final
report_summary -outdir $reports
puts "H3_STAGE_BEGIN final_reports"; flush stdout
report timing > [file join $reports timing.rpt]
report_constraint -all_violators > [file join $reports final_constraints.rpt]
report area > [file join $reports area.rpt]

write_hdl > [file join $out h3_soc_top_syn.v]
write_sdc > [file join $out h3_soc_top_syn.sdc]
write_db -design $design -common [file join $out h3_soc_top_innovus]
puts "H3_STAGE_DONE final_reports"; flush stdout
puts "H3 VKU45 Genus baseline complete: $out"
exit
