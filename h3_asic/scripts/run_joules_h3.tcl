# H3 Joules screening entry point.
# Run inside Joules after exporting the variables below.  The exact database
# reader/activity command is kept explicit because Cadence installations may
# expose slightly different Joules command names.
#
# Required:
#   H3_JOULES_DB       Genus/Innovus database for the selected run
#   H3_ACTIVITY_FILE   SAIF or VCD generated from the matched workload
#   H3_ACTIVITY_FORMAT saif or vcd
#   H3_ACTIVITY_SCOPE  top hierarchy, normally h3_soc_top
#   H3_JOULES_OUT      output directory
#
# Optional metadata only:
#   H3_VOLTAGE         label; does not override the database Liberty voltage
#   H3_PVT             label; does not override the database Liberty corner

foreach name {H3_JOULES_DB H3_ACTIVITY_FILE H3_ACTIVITY_FORMAT H3_ACTIVITY_SCOPE H3_JOULES_OUT} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "[H3] Missing environment variable $name"
    }
}
foreach path {H3_JOULES_DB H3_ACTIVITY_FILE} {
    if {![file exists $::env($path)]} {
        error "[H3] File does not exist: $::env($path)"
    }
}

file mkdir $::env(H3_JOULES_OUT)
set prov [open [file join $::env(H3_JOULES_OUT) POWER_PROVENANCE.txt] w]
puts $prov "tool=joules"
puts $prov "database=$::env(H3_JOULES_DB)"
puts $prov "activity=$::env(H3_ACTIVITY_FILE)"
puts $prov "activity_format=$::env(H3_ACTIVITY_FORMAT)"
puts $prov "scope=$::env(H3_ACTIVITY_SCOPE)"
puts $prov "analysis_corner_source=Liberty views embedded in Genus database"
puts $prov "voltage_metadata_only=[expr {[info exists ::env(H3_VOLTAGE)] ? $::env(H3_VOLTAGE) : {embedded_in_genus_db}}]"
puts $prov "pvt_metadata_only=[expr {[info exists ::env(H3_PVT)] ? $::env(H3_PVT) : {embedded_in_genus_db}}]"
close $prov

# Joules 23.1 command set used by the VKU server. If the local installation
# reports a command-name difference, stop here and keep POWER_PROVENANCE.txt;
# do not silently fall back to vectorless power.
read_db $::env(H3_JOULES_DB)
if {$::env(H3_ACTIVITY_FORMAT) eq "saif"} {
    read_stimulus -file $::env(H3_ACTIVITY_FILE) -format saif \
        -dut_instance $::env(H3_ACTIVITY_SCOPE) -design_root /h3_soc_top \
        -report_missing_signals all \
        -out [file join $::env(H3_JOULES_OUT) activity_mapping.rpt]
} elseif {$::env(H3_ACTIVITY_FORMAT) eq "vcd"} {
    read_stimulus -file $::env(H3_ACTIVITY_FILE) -format vcd \
        -dut_instance $::env(H3_ACTIVITY_SCOPE) -design_root /h3_soc_top \
        -report_missing_signals all \
        -out [file join $::env(H3_JOULES_OUT) activity_mapping.rpt]
} else {
    error "[H3] H3_ACTIVITY_FORMAT must be saif or vcd"
}

set rpt [file join $::env(H3_JOULES_OUT) power_h3_activity.rpt]
compute_power -mode average
report_power -by_hierarchy -out [file join $::env(H3_JOULES_OUT) power_h3_hierarchical.rpt]
report_power -out $rpt
puts "\[H3\] Wrote $rpt"
exit
