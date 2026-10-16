@echo off
setlocal

rem Run from vivado_sim_bundle on Windows, for example:
rem D:\PRJ_SoC\Multi-Context ASCON Accelerator\paper2\paper2_2\ecosecure_gateway\fpga\vivado_sim_bundle

if "%H3_PART%"=="" set H3_PART=xc7z020clg400-1
if "%H3_TOP%"=="" set H3_TOP=pynq_z2_h3_top

echo [H3] Creating Vivado project...
vivado -mode batch -source script/create_project_h3.tcl
if errorlevel 1 exit /b %errorlevel%

echo [H3] Running synthesis smoke...
vivado -mode batch -source script/run_synth_h3.tcl
if errorlevel 1 exit /b %errorlevel%

echo [H3] Running XSim regression...
vivado -mode batch -source script/run_xsim_h3_pre_fpga.tcl
if errorlevel 1 exit /b %errorlevel%

echo [H3] Done.
