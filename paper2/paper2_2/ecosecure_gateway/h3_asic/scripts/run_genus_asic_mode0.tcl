# Candidate layered on the accepted cache-prune + SRAM-port-ICG revision.
# The only new change is the canonical h3_soc_top SIM_MODE default of zero,
# preventing the simulation-only 2048-byte UART RX FIFO from entering ASIC.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_RUN_ID) "h3_asic_mode0_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
