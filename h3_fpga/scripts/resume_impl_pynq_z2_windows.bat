@echo off
rem Resume route/bitstream generation from a completed PYNQ-Z2 synth_1 run.
rem Usage: resume_impl_pynq_z2_windows.bat <run-id> <jobs>
setlocal EnableExtensions
if "%~2"=="" exit /b 2
set "H3_WINDOWS_ROOT=D:\PRJ_SoC\fpga_soc_v2"
set "H3_VIVADO_ROOT=E:\Xilinx\xilinx\Vivado\2021.2"
if not exist "%H3_VIVADO_ROOT%\bin\vivado.bat" exit /b 2
if not exist G:\xilinx\Vivado\2021.2\bin\vivado.bat subst G: E:\Xilinx
cd /d "%H3_WINDOWS_ROOT%" || exit /b 2
call "%H3_VIVADO_ROOT%\settings64.bat" || exit /b %ERRORLEVEL%
set "H3_PROJECT_DIR=%H3_WINDOWS_ROOT%\h3_fpga\vivado_project_%~1"
set "H3_BUILD_JOBS=%~2"
call "%H3_VIVADO_ROOT%\bin\vivado.bat" -mode batch -source h3_fpga\scripts\resume_impl_pynq_z2.tcl
exit /b %ERRORLEVEL%
