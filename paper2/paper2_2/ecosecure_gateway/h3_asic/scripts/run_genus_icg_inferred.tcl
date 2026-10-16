# Controlled low-power experiment: infer foundry ICGs from the existing RTL
# clock-enable style.  This intentionally does not instantiate/gate clocks in
# RTL and does not change frequency, macro selection, PVT or synthesis effort.
# The current source includes the area-safe auth-stage 512x32 mapping.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 1
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_RUN_ID) "h3_icg_inferred_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
