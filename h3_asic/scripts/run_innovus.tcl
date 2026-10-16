# Technology-specific Innovus placeholder. Fill LEF/QRC/macro information
# after the process kit is supplied; it intentionally refuses fake defaults.
if {![info exists ::env(H3_ASIC_WORK)] || ![info exists ::env(H3_STD_LEF)] || ![info exists ::env(H3_CELL_LEF)]} {
    error "Source h3_asic/config/h3_asic.env and provide LEF inputs first"
}
set work $::env(H3_ASIC_WORK)
set_db init_design_netlist [file join $work genus h3_soc_top_syn.v]
set_db init_design_top_cell h3_soc_top
set_db init_design_sdc_file [file join $work genus h3_soc_top_syn.sdc]
set_db init_lef_file [list $::env(H3_STD_LEF) $::env(H3_CELL_LEF)]
puts "H3 Innovus setup loaded; add floorplan, PG, placement, CTS, route, and extraction commands for the supplied PDK."
puts "No signoff result is produced by this setup-only script."
