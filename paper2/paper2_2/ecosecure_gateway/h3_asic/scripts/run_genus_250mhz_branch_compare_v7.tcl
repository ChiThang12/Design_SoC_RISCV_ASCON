# 250-MHz timing/power candidate v7: dedicated forwarded-operand branch compare.
# Relative to ATU-snapshot v6, branch equality/signed/unsigned comparison bypasses
# the general ALU operand muxes. Pipeline depth, redirect, flush and SRAM setup
# are unchanged. Clock gating stays disabled to isolate this RTL mechanism.
set ::env(H3_ENABLE_MACROS) 1
set ::env(H3_ENABLE_CLOCK_GATING) 0
set ::env(H3_GENUS_LOCAL_CPUS) 1
set ::env(H3_SYN_EFFORT) low
set ::env(H3_MAP_EFFORT) low
set ::env(H3_OPT_EFFORT) low
set ::env(H3_SDC) [file normalize [file join [file dirname [info script]] ../constraints/h3_soc_top_250mhz.sdc]]
set ::env(H3_RUN_ID) "h3_250mhz_branch_compare_v7_[clock format [clock seconds] -format %Y%m%d_%H%M%S]"
source [file join [file dirname [info script]] run_genus.tcl]
