# 250-MHz timing/power candidate v5: multiplier dispatch and E1 operand enable.
# Relative to dma_cfg_snapshot_v4, this removes the false ID/EX-flush feedback
# into multiplier dispatch and keeps E1 operands stable when no MUL is issued.
# Keep inferred clock gating disabled so this run measures one RTL mechanism.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_mul_enable_v5_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
