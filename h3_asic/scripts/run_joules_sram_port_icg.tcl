# Joules comparison for the synthesized SRAM-port ICG candidate.
foreach name {H3_JOULES_DB H3_ACTIVITY_FILE H3_ACTIVITY_SCOPE H3_JOULES_OUT} {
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
puts $prov "candidate=sram_port_icg"
puts $prov "database=$::env(H3_JOULES_DB)"
puts $prov "activity=$::env(H3_ACTIVITY_FILE)"
puts $prov "scope=$::env(H3_ACTIVITY_SCOPE)"
puts $prov "analysis_corner_source=Liberty views embedded in Genus database"
close $prov

read_db $::env(H3_JOULES_DB)
read_stimulus -file $::env(H3_ACTIVITY_FILE) -format vcd \
    -dut_instance $::env(H3_ACTIVITY_SCOPE) -design_root /h3_soc_top \
    -report_missing_signals all \
    -out [file join $::env(H3_JOULES_OUT) activity_mapping.rpt]
compute_power -mode average

report_power -out [file join $::env(H3_JOULES_OUT) power_total.rpt]
report_power -by_hierarchy -levels all -sort_by internal \
    -out [file join $::env(H3_JOULES_OUT) power_hierarchy_internal.rpt]
report_power -by_hierarchy -inst /h3_soc_top/u_ascon/u_dma -levels all \
    -sort_by internal -out [file join $::env(H3_JOULES_OUT) dma_hierarchy_internal.rpt]
puts "\[H3\] Wrote SRAM-port ICG Joules reports in $::env(H3_JOULES_OUT)"
exit
