# 250-MHz low-power dataflow candidate v8: explicit SRAM-backed DMA FIFOs.
# RD/WR capacity remains 64/128 beats and FWFT supports one pop per cycle.
# Relative to accepted-direction v7, this intentionally changes only FIFO
# storage implementation. Global inferred clock gating remains disabled.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_dma_sram_fifo_v8_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
