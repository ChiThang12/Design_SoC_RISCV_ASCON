#### Template Script for RTL->Gate-Level Flow (generated from GENUS 16.13-s031_1) 

::legacy::set_attribute common_ui false     ;#run Genus in Legacy UI if Genus is invoked with Common UI
                                             #In this course we always use modern Genus mode (non-legacy)
                                             #Legacy mode = for old customer scripts.
                                             #Modern mode = for new flows and better optimization.
if {[file exists /proc/cpuinfo]} {
  sh grep "model name" /proc/cpuinfo
  sh grep "cpu MHz"    /proc/cpuinfo
}

puts "Hostname : [info hostname]"


##############################################################################
## Preset global variables and attributes
##############################################################################

setDesignMode -process 45

set DESIGN malware_cnn_pipe_top
set GEN_EFF medium
set MAP_OPT_EFF high

set _PREFIX_DIR pipe_v4
set _OUTPUTS_PATH "outputs_synth_${_PREFIX_DIR}"
set _REPORTS_PATH "reports_synth_${_PREFIX_DIR}"
set _LOG_PATH     "logs_synth_${_PREFIX_DIR}"

foreach dir {_OUTPUTS_PATH _REPORTS_PATH _LOG_PATH} {
    if {![file exists [set $dir]]} {
        file mkdir [set $dir]
        puts "Creating directory [set $dir]"
    }
}
set_attribute init_lib_search_path {. ./LIBS/ }
set_attribute script_search_path {. ./scripts_pipe_v4/ } 
set_attribute init_hdl_search_path {. ./src_pipe_v4/ } 
set_attribute information_level 7 
set_attr auto_ungroup none 

###############################################################
## Library setup
###############################################################


create_library_domain { max }
create_library_domain { min }

# max
set_attribute library {                   \
    ./LIBS/gsclib045/timing/slow_vdd1v2_basicCells.lib \
    ./LIBS/lib/max/MEM1_1024X32_slow.lib \
    ./LIBS/lib/max/MEM1_256X32_slow.lib \
    ./LIBS/lib/max/MEM1_4096X32_slow.lib \
    ./LIBS/lib/max/MEM2_1024X32_slow.lib \
    ./LIBS/lib/max/MEM2_128X16_slow.lib \
    ./LIBS/lib/max/MEM2_128X32_slow.lib \
    ./LIBS/lib/max/MEM2_136X32_slow.lib \
    ./LIBS/lib/max/MEM2_2048X32_slow.lib \
    ./LIBS/lib/max/MEM2_4096X32_slow.lib \
    ./LIBS/lib/max/MEM2_512X32_slow.lib \
    	} [find /libraries -library_domain max]

# min
set_attribute library {                   \
    ./LIBS/gsclib045/timing/fast_vdd1v2_basicCells.lib \
    ./LIBS/lib/min/MEM1_1024X32_slow.lib \
    ./LIBS/lib/min/MEM1_256X32_slow.lib \
    ./LIBS/lib/min/MEM1_4096X32_slow.lib \
    ./LIBS/lib/min/MEM2_1024X32_slow.lib \
    ./LIBS/lib/min/MEM2_128X16_slow.lib \
    ./LIBS/lib/min/MEM2_128X32_slow.lib \
    ./LIBS/lib/min/MEM2_136X32_slow.lib \
    ./LIBS/lib/min/MEM2_2048X32_slow.lib \
    ./LIBS/lib/min/MEM2_4096X32_slow.lib \
    ./LIBS/lib/min/MEM2_512X32_slow.lib \
            } [find /libraries -library_domain min]  

set_attribute power_library min [find /libraries -library_domain max] 
set_attribute default true [find /libraries -library_domain max]

# LEF
set_attribute lef_library { \
    ./LIBS/gsclib045/lef/gsclib045_tech.lef \
    ./LIBS/gsclib045/lef/gsclib045_macro.lef \
    ./LIBS/lef/MEM1_1024X32.lef \
    ./LIBS/lef/MEM1_256X32.lef \
    ./LIBS/lef/MEM1_4096X32.lef \
    ./LIBS/lef/MEM2_1024X32.lef \
    ./LIBS/lef/MEM2_128X16.lef \
    ./LIBS/lef/MEM2_128X32.lef \
    ./LIBS/lef/MEM2_136X32.lef \
    ./LIBS/lef/MEM2_2048X32.lef \
    ./LIBS/lef/MEM2_4096X32.lef \
    ./LIBS/lef/MEM2_512X32.lef \
    }

set_attribute qrc_tech_file ./LIBS/gsclib045/qrc/qx/gpdk045.tch
set_attribute hdl_array_naming_style %s\[%d\] 

set_attribute use_scan_seqs_for_non_dft false 

set_attribute lp_insert_clock_gating true 
#set_attribute cts_clock_gating_cells {TLATNTSCAX12 TLATNTSCAX16 TLATNTSCAX2 TLATNTSCAX20 TLATNTSCAX3 TLATNTSCAX4 TLATNTSCAX6 TLATNTSCAX8}
set_attribute lp_insert_discrete_clock_gating_logic true

set_attribute hdl_max_memory_address_range 24576

#enable filename, column, and line number tracking in the datapath report.
set_attribute hdl_track_filename_row_col true

# read_hdl -sv { \
#         malware_cnn_pkg.sv \
#         malware_cnn_accel_core_v2.sv \
#         malware_cnn_accel_top.sv \
#         malware_cnn_bram_1r1w.sv \
#         malware_cnn_conv1_engine.sv \
#         malware_cnn_conv2_engine.sv \
#         malware_cnn_dense1_engine.sv \
#         malware_cnn_dense2_engine.sv \
#         malware_cnn_pe_pipe.sv \
#         malware_cnn_pool_engine.sv \
#         malware_cnn_requant_pipe.sv \
#         malware_cnn_top.sv \
# }

read_hdl -sv { \
        malware_cnn_pkg.sv \
        malware_cnn_bram_1r1w.sv \
        malware_cnn_conv1_engine.sv \
        malware_cnn_conv2_engine.sv \
        malware_cnn_dense1_engine.sv \
        malware_cnn_dense2_engine.sv \
        malware_cnn_pe_pipe.sv \
        malware_cnn_pipe_core.sv \
        malware_cnn_pipe_top.sv \
        malware_cnn_pool_engine.sv \
        malware_cnn_pool_stream_engine.sv \
        malware_cnn_requant_pipe.sv \
}




elaborate $DESIGN
#set_dont_touch [get_cells -hier "*set_dont_touch_*"]

puts "Runtime & Memory after 'read_hdl'"
time_info Elaboration

change_names -verilog -log_change ${_LOG_PATH}/change_names.log
change_names -net -inst -port_bus -subport_bus -subdesign -force -restricted {[ ]}   -replace_str "x" -log_change ${_LOG_PATH}/change_names.log -append_log
change_names -net -inst -port_bus -subport_bus -subdesign -force -restricted "\[ \]" -replace_str "x" -log_change ${_LOG_PATH}/change_names.log -append_log
change_names -net -inst -port_bus -subport_bus -subdesign -force -restricted "/"     -replace_str "x" -log_change ${_LOG_PATH}/change_names.log -append_log
change_names -net -inst -port_bus -subport_bus -subdesign -force -restricted "."     -replace_str "x" -log_change ${_LOG_PATH}/change_names.log -append_log
change_names -net -inst -port_bus -subport_bus -subdesign -force -last_restricted "_" -log_change ${_LOG_PATH}/change_names.log -append_log

check_design -unresolved
#puts ">>> STOP HERE."
#return
####################################################################
## Constraints Setup
####################################################################

read_sdc constraints/init_core.sdc
puts "The number of exceptions is [llength [find /designs/$DESIGN -exception *]]"



#set_attribute force_wireload <wireload name> "/designs/$DESIGN" 
report timing -lint

####################################################################################################
## Synthesizing to generic 
####################################################################################################

set_attribute syn_generic_effort $GEN_EFF 
syn_generic
puts "Runtime & Memory after 'syn_generic'"
time_info GENERIC
write_snapshot -outdir $_REPORTS_PATH -tag generic
report datapath > $_REPORTS_PATH/generic/${DESIGN}_datapath.rpt
report_summary -outdir $_REPORTS_PATH

####################################################################################################
## Synthesizing to gates
####################################################################################################

set_attribute syn_map_effort $MAP_OPT_EFF 
syn_map
puts "Runtime & Memory after 'syn_map'"
time_info MAPPED
write_snapshot -outdir $_REPORTS_PATH -tag map
report_summary -outdir $_REPORTS_PATH
report datapath > $_REPORTS_PATH/map/${DESIGN}_datapath.rpt

##Intermediate netlist for LEC verification..
set_attribute syn_opt_effort $MAP_OPT_EFF 
syn_opt
write_snapshot -outdir $_REPORTS_PATH -tag syn_opt
report_summary -outdir $_REPORTS_PATH

puts "Runtime & Memory after 'syn_opt'"
time_info OPT

write_snapshot -outdir $_REPORTS_PATH -tag final
report_summary -outdir $_REPORTS_PATH
report_timing   >      $_REPORTS_PATH/timing.rpt
report_constraint -all_violators > $_REPORTS_PATH/final_constraints.rpt
write_hdl    > ${_OUTPUTS_PATH}/${DESIGN}.vg
write_sdc    > ${_OUTPUTS_PATH}/${DESIGN}.sdc

#write_design -basename ${_OUTPUTS_PATH}/${DESIGN}_innovus -innovus
write_db -design $DESIGN -common ${_OUTPUTS_PATH}/${DESIGN}_innovus

puts "Final Runtime & Memory."
time_info FINAL
puts "============================"
puts "Synthesis Finished ........."
puts "============================"
exit
