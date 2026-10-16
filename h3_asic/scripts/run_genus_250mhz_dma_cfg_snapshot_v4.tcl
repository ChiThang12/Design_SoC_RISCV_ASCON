# 250-MHz timing candidate v4: latch AD transaction geometry at dma_start.
# Relative to JALR-fastpath v3, DMA feedback no longer traverses the context
# register-bank mux plus ad_len rounding arithmetic. No data-cycle, macro,
# clock-domain, or global clock-gating change. Genus is user-launched.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_dma_cfg_snapshot_v4_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
