# 250-MHz characterization candidate.
# RTL delta: pipeline flush/bubble payload isolation plus measurement-counter
# enables. This removes branch/flush from wide payload-register D paths and
# suppresses switching that has no architectural consumer.
# This remains the current single-clock SoC and does not claim CDC closure.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_cpu_lowpower_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
