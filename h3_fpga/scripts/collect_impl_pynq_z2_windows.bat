@echo off
rem Usage: collect_impl_pynq_z2_windows.bat <target> <run-id>
setlocal EnableExtensions
if "%~2"=="" exit /b 2
set "H3_WINDOWS_ROOT=D:\PRJ_SoC\fpga_soc_v2"
set "H3_VIVADO_ROOT=E:\Xilinx\xilinx\Vivado\2021.2"
if not exist G:\xilinx\Vivado\2021.2\bin\vivado.bat subst G: E:\Xilinx
cd /d "%H3_WINDOWS_ROOT%" || exit /b 2
call "%H3_VIVADO_ROOT%\settings64.bat" || exit /b %ERRORLEVEL%
set "H3_TARGET=%~1"
set "H3_RUN_ID=%~2"
set "H3_PROJECT_DIR=%H3_WINDOWS_ROOT%\h3_fpga\vivado_project_%H3_RUN_ID%"
call "%H3_VIVADO_ROOT%\bin\vivado.bat" -mode batch -source h3_fpga\scripts\collect_impl_pynq_z2.tcl
exit /b %ERRORLEVEL%
