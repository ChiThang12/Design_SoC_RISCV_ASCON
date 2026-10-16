set root [file normalize [file join [file dirname [info script]] ../..]]
set build_dir [file normalize [file join $root fpga build vivado]]
file mkdir $build_dir

create_project ascon_soc $build_dir -part xc7z020clg400-1 -force
set_property target_language Verilog [current_project]
set_property verilog_define {FPGA_TARGET} [current_fileset]
add_files -norecurse [file join $root soc_top.v]
add_files -norecurse [file join $root fpga wrapper top_pynq_z2.v]
add_files -fileset constrs_1 -norecurse [file join $root fpga constraints pynq_z2.xdc]
set_property top top_pynq_z2 [current_fileset]
update_compile_order -fileset sources_1
