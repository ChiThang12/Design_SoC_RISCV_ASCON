# 250-MHz CPU timing/power candidate v2.
#
# Relative to h3_250mhz_cpu_lowpower_20261015_134935, ID/EX control and
# payload updates are separated so branch/hazard flush cannot feed the D mux
# of the wide operand/payload registers. Functional latency is unchanged.
# Genus remains user-launched by project policy.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_cpu_payload_v2_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
