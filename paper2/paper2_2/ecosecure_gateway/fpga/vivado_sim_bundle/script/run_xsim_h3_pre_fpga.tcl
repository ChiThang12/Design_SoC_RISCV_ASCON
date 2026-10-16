# Run H3 pre-FPGA XSim regression using clean design RTL from src/
# and simulation-only tops from sim/tb/.
#
# Usage:
#   vivado -mode batch -source script/run_xsim_h3_pre_fpga.tcl

source [file join [file dirname [info script]] common_h3_vivado.tcl]

set bundle_dir [h3_bundle_dir]
set src_dir    [h3_src_dir]
set sim_tb_dir [h3_sim_tb_dir]
set work_dir   [file join $bundle_dir xsim_work]
file mkdir $work_dir

proc run_case {name top tb_files {defines {}}} {
    global src_dir sim_tb_dir work_dir

    set case_dir [file join $work_dir $name]
    file delete -force $case_dir
    file mkdir $case_dir

    puts "\n\[H3-XSIM\] $name"
    cd $src_dir

    set xvlog_cmd [list xvlog -i $src_dir]
    foreach define $defines {
        lappend xvlog_cmd -d $define
    }
    foreach rtl_file [lsort [glob -nocomplain [file join $src_dir *.v]]] {
        lappend xvlog_cmd $rtl_file
    }
    foreach tb_file $tb_files {
        lappend xvlog_cmd [file join $sim_tb_dir $tb_file]
    }

    puts "\[H3-XSIM\] compile: $xvlog_cmd"
    if {[catch {eval exec $xvlog_cmd} result]} {
        puts $result
        error "\[H3-XSIM\] compile failed: $name"
    } else {
        puts $result
    }

    set xelab_cmd [list xelab $top -s $name]
    puts "\[H3-XSIM\] elaborate: $xelab_cmd"
    if {[catch {eval exec $xelab_cmd} result]} {
        puts $result
        error "\[H3-XSIM\] elaborate failed: $name"
    } else {
        puts $result
    }

    if {$top ne "soc_top"} {
        set xsim_cmd [list xsim $name -runall]
        puts "\[H3-XSIM\] simulate: $xsim_cmd"
        if {[catch {eval exec $xsim_cmd} result]} {
            puts $result
            error "\[H3-XSIM\] simulation failed: $name"
        } else {
            puts $result
        }
    }
}

run_case soc_top_elab soc_top {}
run_case nist_core_no_ad tb_ascon_core_nist_smoke {tb_ascon_core_nist_smoke.v}
run_case nist_core_ad16 tb_ascon_core_nist_smoke {tb_ascon_core_nist_smoke.v} {NIST_AD16}
run_case nist_core_boundary tb_ascon_core_nist_boundary {tb_ascon_core_nist_boundary.v}
run_case axi_slave tb_ascon_axi_slave {tb_ascon_axi_slave.v}
run_case dma_directed tb_ascon_dma {tb_ascon_dma.v}
run_case dma_ad_e2e tb_pic_encrypt {tb_pic_encrypt.v}
run_case dma_stress_128b_to_8k tb_ascon_dma_pipeline_tput {tb_ascon_dma_pipeline_tput.v}

puts "\n\[H3-XSIM\] Completed H3 pre-FPGA XSim command sequence."
