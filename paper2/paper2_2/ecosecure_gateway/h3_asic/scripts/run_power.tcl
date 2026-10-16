# Voltus/Joules power-analysis entry point. The exact commands depend on the
# Cadence release and PDK methodology; do not run without a matched database.
foreach name {H3_ASIC_WORK H3_ACTIVITY_FILE H3_ACTIVITY_SCOPE H3_VOLTAGE H3_PVT} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "Missing environment variable $name"
    }
}
if {![file exists $::env(H3_ACTIVITY_FILE)]} {
    error "Activity file does not exist: $::env(H3_ACTIVITY_FILE)"
}
set report_dir [file join $::env(H3_ASIC_WORK) power]
file mkdir $report_dir
set fh [open [file join $report_dir POWER_PROVENANCE.txt] w]
puts $fh "tool_flow=Cadence power entry point"
puts $fh "activity=$::env(H3_ACTIVITY_FILE)"
puts $fh "scope=$::env(H3_ACTIVITY_SCOPE)"
puts $fh "voltage=$::env(H3_VOLTAGE)"
puts $fh "pvt=$::env(H3_PVT)"
close $fh
puts "Activity/provenance validated. Add the server-specific Voltus or Joules database and report commands here."
