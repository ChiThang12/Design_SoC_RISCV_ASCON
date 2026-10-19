# H3 canonical Genus flow. Source h3_asic/config/h3_asic.env first.
::legacy::set_attribute common_ui false
proc e {n d} { if {[info exists ::env($n)] && $::env($n) ne ""} {return $::env($n)}; return $d }
proc b {n d} { set v [string tolower [e $n $d]]; return [expr {$v eq "1" || $v eq "true" || $v eq "yes"}] }
proc stage {n} { puts "H3_STAGE_BEGIN $n"; flush stdout }
proc done {n} { puts "H3_STAGE_DONE $n"; flush stdout }
set ROOT [file normalize [e H3_ROOT [file join [file dirname [info script]] ../..]]]
set TOP [e H3_TOP h3_soc_top]
set WORK [file normalize [e H3_ASIC_WORK [file join $ROOT h3_asic work]]]
set RUN_ID [e H3_RUN_ID "h3_syn_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"]
set RUN [file join $WORK runs $RUN_ID]
set RPT [file join $RUN reports]; set OUT [file join $RUN outputs_synth]
foreach d [list $RUN $RPT $OUT [file join $RUN logs]] {file mkdir $d}
set FL [file join $ROOT h3_core filelists h3_core_rtl.f]
set SDC [file normalize [e H3_SDC [file join $ROOT h3_asic constraints h3_soc_top.sdc]]]
if {![file exists $FL]} {error "Missing filelist $FL"}; if {![file exists $SDC]} {error "Missing SDC $SDC"}
set SYN [e H3_SYN_EFFORT low]; set MAP [e H3_MAP_EFFORT $SYN]; set OPT [e H3_OPT_EFFORT $SYN]
# The canonical ASIC baseline uses foundry SRAMs.  Leaving this enabled avoids
# expanding H3's large behavioral IMEM/DMEM/cache arrays into standard cells.
# Set H3_ENABLE_MACROS=0 only for the deliberately slow inferred-memory study.
set CPUS [e H3_GENUS_LOCAL_CPUS 1]; set MACRO [b H3_ENABLE_MACROS true]; set CG [b H3_ENABLE_CLOCK_GATING false]
set RTL_DEFINES [e H3_RTL_DEFINES ""]
set PDK [e H3_PDK_ROOT "/home/thangdtc.23ce/synthesis_cnx_vku/LIBS"]
set LS [e H3_LIB_SLOW [file join $PDK gsclib045 timing slow_vdd1v2_basicCells.lib]]
set LF [e H3_LIB_FAST [file join $PDK gsclib045 timing fast_vdd1v2_basicCells.lib]]
set TL [e H3_STD_LEF [file join $PDK gsclib045 lef gsclib045_tech.lef]]
set CL [e H3_CELL_LEF [file join $PDK gsclib045 lef gsclib045_macro.lef]]
set Q [e H3_QRC_TECH [file join $PDK gsclib045 qrc qx gpdk045.tch]]
foreach p [list $LS $LF $TL $CL $Q] {if {![file exists $p]} {error "Missing technology input $p"}}
set MAX [list $LS]; set MIN [list $LF]; set LEF [list $TL $CL]
if {$MACRO} {foreach m [list MEM1_256X32 MEM2_512X32 MEM2_1024X32 MEM2_4096X32] {
    set x [file join $PDK lib max ${m}_slow.lib]; set y [file join $PDK lib min ${m}_slow.lib]; set z [file join $PDK lef ${m}.lef]
    foreach p [list $x $y $z] {if {![file exists $p]} {error "Missing SRAM collateral $p"}}
    lappend MAX $x; lappend MIN $y; lappend LEF $z
}}
set F [open [file join $RUN RUN_PROVENANCE.txt] w]
foreach {k v} [list run_id $RUN_ID top $TOP filelist $FL sdc $SDC memory_implementation [expr {$MACRO ? {macro_mapped_selected} : {inferred_standard_cell_baseline}}] synthesis_effort $SYN map_effort $MAP opt_effort $OPT local_cpus $CPUS clock_gating $CG clock_gating_strategy [expr {$CG ? {genus_inferred_library_icg} : {disabled}}] macros_enabled $MACRO] {puts $F "$k=$v"}; close $F
set_attribute init_lib_search_path [list $PDK]; set_attribute init_hdl_search_path [list $ROOT]
set_attribute information_level 5; set_attribute auto_ungroup none; set_multi_cpu_usage -local_cpu $CPUS
set_attribute hdl_array_naming_style %s\[%d\]; set_attribute hdl_track_filename_row_col true
if {$CG} {
    # Infer technology-library ICG cells from existing sequential enables.
    # Never create an RTL "clk & enable" clock: the Liberty
    # clock_gating_integrated_cell declaration selects a latch-based cell and
    # keeps generated-clock, scan and CTS handling inside the Cadence flow.
    set_attribute lp_insert_clock_gating true
    set_attribute lp_insert_discrete_clock_gating_logic true
}
stage library_setup; create_library_domain {max}; create_library_domain {min}
set_attribute library $MAX [find /libraries -library_domain max]; set_attribute library $MIN [find /libraries -library_domain min]
set_attribute power_library min [find /libraries -library_domain max]; set_attribute default true [find /libraries -library_domain max]
set_attribute lef_library $LEF; set_attribute qrc_tech_file $Q; done library_setup
proc read_fl {f root} {set h [open $f r]; set a {}; while {[gets $h l]>=0} {set l [string trim $l]; if {$l eq "" || [string match "#*" $l]} {continue}; if {[file pathtype $l] eq "absolute"} {set x [file normalize $l]} else {set x [file normalize [file join $root $l]]}; if {![file exists $x]} {close $h; error "Missing RTL $x"}; lappend a $x}; close $h; return $a}
stage read_hdl
set HDL_DEFINES {}
if {$MACRO} {lappend HDL_DEFINES ASIC_SRAM_MACRO}
foreach d $RTL_DEFINES {if {$d ne ""} {lappend HDL_DEFINES $d}}
if {[llength $HDL_DEFINES] > 0} {
    # Do not elaborate the large behavioral IMEM/DMEM/cache arrays into
    # standard-cell logic.  The wrapper modules then instantiate the PDK SRAM
    # macros explicitly, which is the intended ASIC/low-power implementation.
    read_hdl -sv -define $HDL_DEFINES [read_fl $FL $ROOT]
} else {
    read_hdl -sv [read_fl $FL $ROOT]
}
done read_hdl
stage elaborate; elaborate $TOP; done elaborate
stage check_design; check_design -unresolved > [file join $RPT check_design_unresolved.rpt]; done check_design
stage read_sdc; read_sdc $SDC; done read_sdc
stage timing_lint; report timing -lint > [file join $RPT timing_lint.rpt]; done timing_lint
stage syn_generic; set_attribute syn_generic_effort $SYN; syn_generic; report qor > [file join $RPT generic_qor.rpt]; done syn_generic
stage syn_map; set_attribute syn_map_effort $MAP; syn_map; report qor > [file join $RPT map_qor.rpt]; report area > [file join $RPT map_area.rpt]; done syn_map
stage syn_opt; set_attribute syn_opt_effort $OPT; syn_opt; done syn_opt
stage final_reports
report timing > [file join $RPT timing.rpt]
# Genus 23.10 legacy UI has no "report constraint" subcommand.  Design-rule
# violations are the supported pre-layout constraint/DCR evidence here.
report design_rules > [file join $RPT final_constraints.rpt]
report area > [file join $RPT area.rpt]; report gates > [file join $RPT gates.rpt]; report qor > [file join $RPT qor.rpt]; report power > [file join $RPT power.rpt]
write_hdl > [file join $OUT ${TOP}.vg]; write_sdc > [file join $OUT ${TOP}.sdc]; write_db -design $TOP -common [file join $OUT ${TOP}_innovus]
done final_reports; puts "H3_SYNTHESIS_FINISHED RUN_DIR=$RUN"; exit
