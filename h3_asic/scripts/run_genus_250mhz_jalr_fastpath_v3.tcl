# 250-MHz CPU timing candidate v3: dedicated JALR forwarding/add path.
# Relative to payload-v2, JALR bypasses the general eight-way ALU operand mux.
# No pipeline stage, architectural latency, memory topology, or clock policy
# changes. Genus remains user-launched by project policy.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_jalr_fastpath_v3_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
