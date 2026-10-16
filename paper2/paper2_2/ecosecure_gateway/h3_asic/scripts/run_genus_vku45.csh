#!/bin/csh -f
# Cadence launcher for the server, where tool setup is C-shell but project
# configuration is Bash.  Do not source h3_asic.env directly in C-shell.

set project_root = "$cwd"
if (! -f "$project_root/h3_asic/config/h3_asic.env") then
    echo "Run this launcher from the EcoSecure project root."
    exit 2
endif
if (! $?H3_RUN_ID) then
    setenv H3_RUN_ID "phase3_genus_baseline_`date +%Y%m%d_%H%M%S`"
endif

source ~/.tool_setup.csh
cd "$project_root"
bash -lc 'source h3_asic/config/h3_asic.env && : "${H3_MEMORY_IMPL:=inferred_standard_cell_baseline}" && export H3_MEMORY_IMPL && bash h3_asic/scripts/check_inputs.sh && exec genus -batch -files h3_asic/scripts/run_genus_vku45.tcl' |& tee "h3_asic/work/${H3_RUN_ID}.genus.console.log"
exit $status
