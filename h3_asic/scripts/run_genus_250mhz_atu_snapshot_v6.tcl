# 250-MHz timing/power candidate v6: transaction-boundary ATU address snapshot.
# Relative to multiplier-enable v5, the translated payload source address is
# captured on dma_start. This cuts the ATU compare/adder from the AXI read
# address-register path and keeps the read source stable in flight. The write
# engine already captures the translated destination on dma_start.
# Keep inferred clock gating disabled so this run measures one RTL mechanism.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_atu_snapshot_v6_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
