# Candidate: gate only SRAM macro clock pins with the GPDK45 latch-based ICG,
# using the existing access-qualified CE conditions.  Global/domain Genus
# clock-gating remains disabled so this run measures one mechanism only.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_RUN_ID) "h3_sram_port_icg_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
