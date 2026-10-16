# Candidate: physically omit cache SRAMs that cannot be used by the selected
# single-core/no-I-cache H3 configuration.  Keep all synthesis controls equal
# to the accepted authstage-512 run so the PPA delta is attributable to RTL.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_RUN_ID) "h3_cache_prune_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
