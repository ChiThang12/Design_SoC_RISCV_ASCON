# Standalone replay for the frozen H3 CPU-ICG Stage-B PD handoff package.
# Requires H3_PDK_ROOT to point to the licensed standard-cell/SRAM PDK root.
::legacy::set_attribute common_ui false

proc h3_env {name default_value} {
    if {[info exists ::env($name)] && $::env($name) ne ""} { return $::env($name) }
    return $default_value
}
proc h3_stage {name} { puts "H3_PD_STAGE_BEGIN $name"; flush stdout }
proc h3_done {name} { puts "H3_PD_STAGE_DONE $name"; flush stdout }
proc h3_read_filelist {file root} {
    set fh [open $file r]
    set files {}
    while {[gets $fh line] >= 0} {
        set line [string trim $line]
        if {$line eq "" || [string match "#*" $line]} { continue }
        set path [file normalize [file join $root $line]]
        if {![file exists $path]} { close $fh; error "Missing RTL $path" }
        lappend files $path
    }
    close $fh
    return $files
}

set ROOT [file normalize [file join [file dirname [info script]] ..]]
set TOP [h3_env H3_TOP h3_soc_top]
set FILELIST [file join $ROOT src filelists h3_soc_top_icg.f]
set SDC [h3_env H3_SDC [file join $ROOT constraints h3_soc_top_250mhz_cpu_icg.sdc]]
set WORK [h3_env H3_PD_WORK [file join $ROOT work]]
set RUN_ID [h3_env H3_RUN_ID "h3_pd_cpu_icg_stageb_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"]
set RUN [file join $WORK runs $RUN_ID]
set REPORTS [file join $RUN reports]
set OUTPUTS [file join $RUN outputs_synth]
foreach dir [list $RUN $REPORTS $OUTPUTS] { file mkdir $dir }
foreach file [list $FILELIST $SDC] { if {![file exists $file]} { error "Missing input $file" } }

if {![info exists ::env(H3_PDK_ROOT)] || $::env(H3_PDK_ROOT) eq ""} {
    error "Set H3_PDK_ROOT to the licensed PDK LIBS root before running"
}
set PDK $::env(H3_PDK_ROOT)
set LIB_SLOW [file join $PDK gsclib045 timing slow_vdd1v2_basicCells.lib]
set LIB_FAST [file join $PDK gsclib045 timing fast_vdd1v2_basicCells.lib]
set TECH_LEF [file join $PDK gsclib045 lef gsclib045_tech.lef]
set CELL_LEF [file join $PDK gsclib045 lef gsclib045_macro.lef]
set QRC_TECH [file join $PDK gsclib045 qrc qx gpdk045.tch]
set MAX_LIBS [list $LIB_SLOW]
set MIN_LIBS [list $LIB_FAST]
set LEFS [list $TECH_LEF $CELL_LEF]
foreach macro {MEM1_256X32 MEM2_512X32 MEM2_1024X32 MEM2_4096X32} {
    lappend MAX_LIBS [file join $PDK lib max ${macro}_slow.lib]
    lappend MIN_LIBS [file join $PDK lib min ${macro}_slow.lib]
    lappend LEFS [file join $PDK lef ${macro}.lef]
}
foreach file [concat $MAX_LIBS $MIN_LIBS $LEFS [list $QRC_TECH]] {
    if {![file exists $file]} { error "Missing PDK collateral $file" }
}

set provenance [open [file join $RUN RUN_PROVENANCE.txt] w]
puts $provenance "package=h3_asic_pd"
puts $provenance "canonical_reference_run=h3_250mhz_cpu_icg_stageb_20261017_081231"
puts $provenance "top=$TOP"
puts $provenance "filelist=$FILELIST"
puts $provenance "sdc=$SDC"
puts $provenance "rtl_defines=ASIC_SRAM_MACRO H3_ENABLE_CPU_WFI_ICG"
puts $provenance "global_inferred_clock_gating=disabled"
puts $provenance "synthesis_effort=low"
puts $provenance "map_effort=low"
puts $provenance "opt_effort=low"
puts $provenance "local_cpus=1"
close $provenance

set_attribute init_lib_search_path [list $PDK]
set_attribute init_hdl_search_path [list $ROOT]
set_attribute information_level 5
set_attribute auto_ungroup none
set_multi_cpu_usage -local_cpu 1
set_attribute hdl_array_naming_style %s\[%d\]
set_attribute hdl_track_filename_row_col true

h3_stage library_setup
create_library_domain {max}
create_library_domain {min}
set_attribute library $MAX_LIBS [find /libraries -library_domain max]
set_attribute library $MIN_LIBS [find /libraries -library_domain min]
set_attribute power_library min [find /libraries -library_domain max]
set_attribute default true [find /libraries -library_domain max]
set_attribute lef_library $LEFS
set_attribute qrc_tech_file $QRC_TECH
h3_done library_setup

h3_stage read_elaborate
read_hdl -sv -define {ASIC_SRAM_MACRO H3_ENABLE_CPU_WFI_ICG} [h3_read_filelist $FILELIST $ROOT]
elaborate $TOP
check_design -unresolved > [file join $REPORTS check_design_unresolved.rpt]
h3_done read_elaborate

h3_stage constraints
read_sdc $SDC
report timing -lint > [file join $REPORTS timing_lint.rpt]
h3_done constraints

h3_stage synthesize
set_attribute syn_generic_effort low
syn_generic
report qor > [file join $REPORTS generic_qor.rpt]
set_attribute syn_map_effort low
syn_map
report qor > [file join $REPORTS map_qor.rpt]
set_attribute syn_opt_effort low
syn_opt
h3_done synthesize

h3_stage reports_export
report timing > [file join $REPORTS timing.rpt]
report design_rules > [file join $REPORTS final_constraints.rpt]
report qor > [file join $REPORTS qor.rpt]
report area > [file join $REPORTS area.rpt]
report gates > [file join $REPORTS gates.rpt]
report power > [file join $REPORTS power.rpt]
write_hdl > [file join $OUTPUTS ${TOP}.vg]
write_sdc > [file join $OUTPUTS ${TOP}.sdc]
write_db -design $TOP -common [file join $OUTPUTS ${TOP}_innovus]
h3_done reports_export
puts "H3_PD_SYNTHESIS_FINISHED RUN_DIR=$RUN"
exit
