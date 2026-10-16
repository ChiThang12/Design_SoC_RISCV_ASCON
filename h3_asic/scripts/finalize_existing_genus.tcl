# Recover a completed Genus run whose reports were interrupted by an older
# script. Source this from the existing legacy_genus prompt; it does not rerun
# read_hdl, elaborate, syn_generic, syn_map, or syn_opt.
::legacy::set_attribute common_ui false

set root [file normalize [file join [file dirname [info script]] ../..]]
set runs [glob -nocomplain -directory [file join $root h3_asic work runs] *]
set run ""
set newest -1
foreach candidate $runs {
    if {[file isdirectory $candidate] && [file exists [file join $candidate RUN_PROVENANCE.txt]]} {
        set stamp [file mtime [file join $candidate RUN_PROVENANCE.txt]]
        if {$stamp > $newest} { set newest $stamp; set run $candidate }
    }
}
if {$run eq ""} { error "No H3 Genus run directory with RUN_PROVENANCE.txt found" }

set reports [file join $run reports]
set outputs [file join $run outputs_synth]
file mkdir $reports
file mkdir $outputs
puts "H3_FINALIZE_EXISTING_RUN=$run"

report timing > [file join $reports timing.rpt]
report design_rules > [file join $reports final_constraints.rpt]
report area > [file join $reports area.rpt]
report gates > [file join $reports gates.rpt]
report qor > [file join $reports qor.rpt]
report power > [file join $reports power.rpt]
write_hdl > [file join $outputs h3_soc_top.vg]
write_sdc > [file join $outputs h3_soc_top.sdc]
write_db -design h3_soc_top -common [file join $outputs h3_soc_top_innovus]
puts "H3_FINALIZE_COMPLETE=$run"
