# H3 RTL-to-gate Genus flow for the VKU 45 nm teaching PDK.
# Launch from the EcoSecure root after sourcing ~/.tool_setup.csh:
#   genus -f scripts/run_syn.tcl
# This file is intentionally self-contained: it requires no shell variables.
#
# Memory implementation is selected by ASIC_SRAM_MACRO below.  The RTL keeps
# behavioral arrays for FPGA/simulation; Genus selects qualified macro
# wrappers for auth-stage, IMEM, DMEM, and cache-data stores.

::legacy::set_attribute common_ui false

proc h3_stage_begin {name} {
    puts "H3_STAGE_BEGIN $name"
    flush stdout
}
proc h3_stage_done {name} {
    puts "H3_STAGE_DONE $name"
    flush stdout
}

setDesignMode -process 45
# Genus overloads the Tcl "pwd" command to return its design hierarchy root
# ("/") instead of the Unix working directory.  Ask the shell explicitly so
# this remains self-contained when launched as: genus -f scripts/run_syn.tcl.
set ROOT [file normalize [string trim [exec /bin/pwd]]]
if {![file exists [file join $ROOT h3_core rtl h3_soc_top.v]]} {
    error "Run from the EcoSecure root: expected h3_core/rtl/h3_soc_top.v under $ROOT"
}

set DESIGN h3_soc_top
set GEN_EFF medium
set MAP_OPT_EFF high
set WORK [file join $ROOT h3_asic work]
# Default matches the server reference project.  H3_PDK_ROOT is an optional
# override for another server; no environment variable is required normally.
set PDK_ROOT /home/thangdtc.23ce/synthesis_cnx_vku/LIBS
if {[info exists ::env(H3_PDK_ROOT)] && $::env(H3_PDK_ROOT) ne ""} {
    set PDK_ROOT [file normalize $::env(H3_PDK_ROOT)]
}
set LIB_SLOW [file join $PDK_ROOT gsclib045 timing slow_vdd1v2_basicCells.lib]
set LIB_FAST [file join $PDK_ROOT gsclib045 timing fast_vdd1v2_basicCells.lib]
set TECH_LEF [file join $PDK_ROOT gsclib045 lef gsclib045_tech.lef]
set CELL_LEF [file join $PDK_ROOT gsclib045 lef gsclib045_macro.lef]
set QRC_TECH [file join $PDK_ROOT gsclib045 qrc qx gpdk045.tch]
set MEM1_256_MAX [file join $PDK_ROOT lib max MEM1_256X32_slow.lib]
set MEM1_256_MIN [file join $PDK_ROOT lib min MEM1_256X32_slow.lib]
set MEM1_256_LEF [file join $PDK_ROOT lef MEM1_256X32.lef]
set MEM2_1024_MAX [file join $PDK_ROOT lib max MEM2_1024X32_slow.lib]
set MEM2_1024_MIN [file join $PDK_ROOT lib min MEM2_1024X32_slow.lib]
set MEM2_1024_LEF [file join $PDK_ROOT lef MEM2_1024X32.lef]
set MEM2_4096_MAX [file join $PDK_ROOT lib max MEM2_4096X32_slow.lib]
set MEM2_4096_MIN [file join $PDK_ROOT lib min MEM2_4096X32_slow.lib]
set MEM2_4096_LEF [file join $PDK_ROOT lef MEM2_4096X32.lef]
foreach required [list $LIB_SLOW $LIB_FAST $TECH_LEF $CELL_LEF $QRC_TECH \
                       $MEM1_256_MAX $MEM1_256_MIN $MEM1_256_LEF \
                       $MEM2_1024_MAX $MEM2_1024_MIN $MEM2_1024_LEF \
                       $MEM2_4096_MAX $MEM2_4096_MIN $MEM2_4096_LEF] {
    if {![file exists $required]} { error "Missing PDK collateral: $required" }
}
set RUN_ID "h3_syn_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
set RUN_DIR [file join $WORK runs $RUN_ID]
set OUTPUTS_PATH [file join $RUN_DIR outputs_synth]
set REPORTS_PATH [file join $RUN_DIR reports_synth]
set LOG_PATH [file join $RUN_DIR logs]
foreach dir [list $RUN_DIR $OUTPUTS_PATH $REPORTS_PATH $LOG_PATH] {
    file mkdir $dir
}
set MEMORY_IMPL macro_mapped_auth_MEM2_1024X32__imem_dmem_MEM2_4096X32__cache_data_MEM1_256X32
set provenance [open [file join $RUN_DIR RUN_PROVENANCE.txt] w]
puts $provenance "run_id=$RUN_ID"
puts $provenance "stage=Genus pre-layout RTL-to-gate synthesis"
puts $provenance "top=$DESIGN"
puts $provenance "clock_period_ns=10.0"
puts $provenance "max_pvt=PVT_1P08V_125C"
puts $provenance "max_voltage_v=1.08"
puts $provenance "min_pvt=PVT_1P32V_0C"
puts $provenance "min_voltage_v=1.32"
puts $provenance "memory_implementation=$MEMORY_IMPL"
puts $provenance "power_method=Genus vectorless default activity (not signoff power)"
puts $provenance "asic_imem_boot=UART 8N1, 115200 baud, full 64KiB little-endian image"
puts $provenance "lib_slow=$LIB_SLOW"
puts $provenance "lib_fast=$LIB_FAST"
puts $provenance "macro_max=$MEM1_256_MAX"
puts $provenance "macro_min=$MEM1_256_MIN"
puts $provenance "macro_lef=$MEM1_256_LEF"
puts $provenance "macro_max=$MEM2_1024_MAX"
puts $provenance "macro_min=$MEM2_1024_MIN"
puts $provenance "macro_lef=$MEM2_1024_LEF"
puts $provenance "macro_max=$MEM2_4096_MAX"
puts $provenance "macro_min=$MEM2_4096_MIN"
puts $provenance "macro_lef=$MEM2_4096_LEF"
puts $provenance "sdc=[file join $ROOT h3_asic constraints h3_soc_top.sdc]"
close $provenance

puts "H3_RUN_ID=$RUN_ID"
puts "H3_TOP=$DESIGN"
puts "H3_MEMORY_IMPL=$MEMORY_IMPL"
puts "Hostname: [info hostname]"
flush stdout

set_attribute init_lib_search_path [list $PDK_ROOT]
set_attribute init_hdl_search_path [list $ROOT]
set_attribute script_search_path [list [file join $ROOT scripts] [file join $ROOT h3_asic scripts]]
set_attribute information_level 7
set_attr auto_ungroup none
set_multi_cpu_usage -local_cpu 2
set_attribute hdl_array_naming_style %s\[%d\]
set_attribute hdl_track_filename_row_col true

h3_stage_begin library_setup
create_library_domain {max}
create_library_domain {min}
set_attribute library [list $LIB_SLOW $MEM1_256_MAX $MEM2_1024_MAX $MEM2_4096_MAX] [find /libraries -library_domain max]
set_attribute library [list $LIB_FAST $MEM1_256_MIN $MEM2_1024_MIN $MEM2_4096_MIN] [find /libraries -library_domain min]
set_attribute power_library min [find /libraries -library_domain max]
set_attribute default true [find /libraries -library_domain max]
set_attribute lef_library [list $TECH_LEF $CELL_LEF $MEM1_256_LEF $MEM2_1024_LEF $MEM2_4096_LEF]
set_attribute qrc_tech_file $QRC_TECH
h3_stage_done library_setup

h3_stage_begin read_hdl
read_hdl -sv -define SYNTHESIS -define ASIC_SRAM_MACRO -f [file join $ROOT h3_core filelists h3_core_rtl.f]
h3_stage_done read_hdl

h3_stage_begin elaborate
elaborate $DESIGN
h3_stage_done elaborate
puts "Runtime & Memory after 'elaborate'"
time_info Elaboration

# Naming cleanup follows the server reference flow. It is non-functional and
# happens before SDC is read, so all constraints refer to the final names.
catch {change_names -verilog -log_change [file join $LOG_PATH change_names.log]} name_status
if {$name_status ne ""} { puts "H3_NOTE change_names: $name_status" }

h3_stage_begin check_design
check_design -unresolved > [file join $REPORTS_PATH check_design.rpt]
h3_stage_done check_design

h3_stage_begin read_sdc
set SDC_FILE [file join $ROOT h3_asic constraints h3_soc_top.sdc]
if {![file exists $SDC_FILE]} { error "Missing ASIC SDC: $SDC_FILE" }
read_sdc $SDC_FILE
h3_stage_done read_sdc

h3_stage_begin timing_lint
report timing -lint > [file join $REPORTS_PATH timing_lint.rpt]
h3_stage_done timing_lint

h3_stage_begin syn_generic
set_attribute syn_generic_effort $GEN_EFF
syn_generic
h3_stage_done syn_generic
puts "Runtime & Memory after 'syn_generic'"
time_info GENERIC
write_snapshot -outdir $REPORTS_PATH -tag generic
report_summary -outdir $REPORTS_PATH

h3_stage_begin syn_map
set_attribute syn_map_effort $MAP_OPT_EFF
syn_map
h3_stage_done syn_map
puts "Runtime & Memory after 'syn_map'"
time_info MAPPED
write_snapshot -outdir $REPORTS_PATH -tag map
report_summary -outdir $REPORTS_PATH

h3_stage_begin syn_opt
set_attribute syn_opt_effort $MAP_OPT_EFF
syn_opt
h3_stage_done syn_opt
puts "Runtime & Memory after 'syn_opt'"
time_info OPT
write_snapshot -outdir $REPORTS_PATH -tag syn_opt

h3_stage_begin final_reports
write_snapshot -outdir $REPORTS_PATH -tag final
report_summary -outdir $REPORTS_PATH
report timing > [file join $REPORTS_PATH timing.rpt]
report constraint -all_violators > [file join $REPORTS_PATH final_constraints.rpt]
report area > [file join $REPORTS_PATH area.rpt]
report gates > [file join $REPORTS_PATH gates.rpt]
report qor > [file join $REPORTS_PATH qor.rpt]
report power > [file join $REPORTS_PATH power.rpt]
write_hdl > [file join $OUTPUTS_PATH ${DESIGN}.vg]
write_sdc > [file join $OUTPUTS_PATH ${DESIGN}.sdc]
write_db -design $DESIGN -common [file join $OUTPUTS_PATH ${DESIGN}_innovus]
h3_stage_done final_reports

puts "Final Runtime & Memory."
time_info FINAL
puts "============================"
puts "H3 Synthesis Finished"
puts "RUN_DIR=$RUN_DIR"
puts "============================"
flush stdout
exit
