# Deep Joules profile for the measured DMA hotspot.  This is read-only against
# an existing Genus DB and activity file; it does not synthesize or modify RTL.
foreach name {H3_JOULES_DB H3_ACTIVITY_FILE H3_ACTIVITY_FORMAT H3_ACTIVITY_SCOPE H3_JOULES_OUT} {
    if {![info exists ::env($name)] || $::env($name) eq ""} {
        error "[H3] Missing environment variable $name"
    }
}
foreach path {H3_JOULES_DB H3_ACTIVITY_FILE} {
    if {![file exists $::env($path)]} {
        error "[H3] File does not exist: $::env($path)"
    }
}

file mkdir $::env(H3_JOULES_OUT)
read_db $::env(H3_JOULES_DB)
read_stimulus -file $::env(H3_ACTIVITY_FILE) -format $::env(H3_ACTIVITY_FORMAT) \
    -dut_instance $::env(H3_ACTIVITY_SCOPE) -design_root /h3_soc_top \
    -report_missing_signals all \
    -out [file join $::env(H3_JOULES_OUT) activity_mapping.rpt]
compute_power -mode average

# Preserve enough depth to separate FIFO storage, controller, read/write
# engines, ATU/snoop logic and auth-stage SRAM under u_dma.
report_power -by_hierarchy -inst /h3_soc_top/u_ascon/u_dma -levels all \
    -sort_by internal -out [file join $::env(H3_JOULES_OUT) dma_hierarchy_internal.rpt]
report_power -by_hierarchy -inst /h3_soc_top/u_ascon/u_dma -levels all \
    -sort_by switching -out [file join $::env(H3_JOULES_OUT) dma_hierarchy_switching.rpt]
report_power -by_leaf_instance -inst /h3_soc_top/u_ascon/u_dma \
    -out [file join $::env(H3_JOULES_OUT) dma_leaf_instances.rpt]
puts "\[H3\] Wrote DMA-deep Joules reports in $::env(H3_JOULES_OUT)"
exit
