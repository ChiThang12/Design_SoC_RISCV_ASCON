# Create a clean Vivado project for the H3 RTL bundle.
#
# Usage:
#   vivado -mode batch -source script/create_project_h3.tcl
#
# Optional environment overrides:
#   H3_PROJECT_NAME=h3_vivado
#   H3_PART=xc7z020clg400-1
#   H3_TOP=pynq_z2_h3_top
#   H3_XDC=constraints/pynq_z2_h3_100mhz.xdc

source [file join [file dirname [info script]] common_h3_vivado.tcl]

set bundle_dir   [h3_bundle_dir]
set work_dir     [h3_work_dir]
set project_name [h3_get_env_or_default H3_PROJECT_NAME h3_vivado]
set project_dir  [file join $work_dir $project_name]
set part_name    [h3_part]
set top_name     [h3_top]
set xdc_file     [h3_xdc]
set rtl_files    [h3_read_design_filelist]

file mkdir $work_dir
create_project -force $project_name $project_dir -part $part_name

add_files -fileset sources_1 $rtl_files
if {[file exists $xdc_file]} {
    add_files -fileset constrs_1 [list $xdc_file]
}
set_property top $top_name [current_fileset]
update_compile_order -fileset sources_1

set_property target_language Verilog [current_project]
set_property simulator_language Verilog [current_project]

puts "\n\[H3\] Project created"
puts "\[H3\] Project : $project_dir/$project_name.xpr"
puts "\[H3\] Part    : $part_name"
puts "\[H3\] Top     : $top_name"
puts "\[H3\] XDC     : $xdc_file"
puts "\[H3\] RTL     : [llength $rtl_files] files"

close_project
