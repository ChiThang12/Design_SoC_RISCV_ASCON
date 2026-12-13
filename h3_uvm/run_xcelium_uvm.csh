#!/bin/csh -f
# Self-contained UVM + Golden Reference + Functional & Code Coverage on Cadence Xcelium
# Usage: cd ~/h3_uvm && csh run_xcelium_uvm.csh

if ( -f ~/.tool_setup.csh ) then
    source ~/.tool_setup.csh
endif

set xrun_bin = "/root/cadence/installs/XCELIUM2309/tools/xcelium/bin/xrun"
if ( ! -x "$xrun_bin" ) then
    set xrun_bin = `which xrun`
endif

"$xrun_bin" -64bit -sv -uvm -uvmhome CDNS-1.2 \
    -timescale 1ns/1ps \
    -access +rwc \
    -coverage all -covoverwrite -covdut ascon_ip_top \
    -f ascon_rtl.f \
    ascon_uvm_if.sv \
    ascon_uvm_pkg.sv \
    tb_ascon_uvm_top.sv \
    +UVM_TESTNAME=ascon_throughput_test \
    -l xrun_ascon_uvm.log

# Dump text Code + Functional Coverage summary via Cadence IMC (if available)
set imc_bin = `which imc >& /dev/null && which imc || echo "/root/cadence/installs/XCELIUM2309/tools/bin/imc"`
if ( -d cov_work/scope/test && -x "$imc_bin" ) then
    "$imc_bin" -exec << 'EOF'
load -run cov_work/scope/test
report -summary -all -out imc_coverage_summary.txt
exit
EOF
endif
