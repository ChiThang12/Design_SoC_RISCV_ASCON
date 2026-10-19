# Matched CPU-ICG power reference. User-run Genus only.
# The explicit ICG cell remains in the netlist; H3_ENABLE_CPU_WFI_ICG is
# intentionally omitted so its enable is permanently open during WFI.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_RTL_DEFINES) {}
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz_cpu_icg.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_cpu_icg_ungated_ref_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
