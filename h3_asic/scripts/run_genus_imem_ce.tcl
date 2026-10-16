# Controlled Phase-4 RTL candidate: gate the otherwise-idle IMEM AXI/burst
# macro read port.  Keep the exact baseline synthesis configuration so QoR is
# attributable to h3_core/rtl/inst_mem.v only.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_RUN_ID) "h3_imem_burst_ce_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
