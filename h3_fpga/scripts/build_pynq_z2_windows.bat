@echo off
rem Native-Windows Vivado implementation launcher for the PYNQ-Z2 H3 build.
rem Usage: build_pynq_z2_windows.bat <target> <jobs> <cpu-icg 0|1> <run-id> [impl-explore 0|1]
setlocal EnableExtensions

if "%~4"=="" (
    echo Usage: %~nx0 ^<target^> ^<jobs^> ^<cpu-icg 0^|1^> ^<run-id^>
    exit /b 2
)

set "H3_WINDOWS_ROOT=D:\PRJ_SoC\fpga_soc_v2"
set "H3_VIVADO_BAT=E:\Xilinx\xilinx\Vivado\2021.2\bin\vivado.bat"
set "H3_VIVADO_SETTINGS_BAT=E:\Xilinx\xilinx\Vivado\2021.2\settings64.bat"

if not exist "%H3_VIVADO_BAT%" (
    echo ERROR: Vivado launcher missing: %H3_VIVADO_BAT%
    exit /b 2
)
if not exist "%H3_VIVADO_SETTINGS_BAT%" (
    echo ERROR: Vivado settings script missing: %H3_VIVADO_SETTINGS_BAT%
    exit /b 2
)
if not exist "%H3_WINDOWS_ROOT%\h3_fpga\scripts\build_pynq_z2.tcl" (
    echo ERROR: build Tcl missing under: %H3_WINDOWS_ROOT%
    exit /b 2
)

rem Vivado 2021.2 in this installation retains a G:\xilinx reference.
if not exist G:\xilinx\Vivado\2021.2\bin\vivado.bat subst G: E:\Xilinx

cd /d "%H3_WINDOWS_ROOT%" || exit /b 2
call "%H3_VIVADO_SETTINGS_BAT%" || exit /b %ERRORLEVEL%

set "H3_TARGET=%~1"
set "H3_BUILD_JOBS=%~2"
set "H3_CPU_ICG_ENABLE=%~3"
set "H3_RUN_ID=%~4"
set "H3_IMPL_EXPLORE=%~5"
if "%H3_IMPL_EXPLORE%"=="" set "H3_IMPL_EXPLORE=0"
set "H3_PROJECT_DIR=%H3_WINDOWS_ROOT%\h3_fpga\vivado_project_%H3_RUN_ID%"

echo [H3] Native Windows source build: %H3_RUN_ID%
echo [H3] Target=%H3_TARGET% Jobs=%H3_BUILD_JOBS% CPU_ICG=%H3_CPU_ICG_ENABLE% Explore=%H3_IMPL_EXPLORE%
call "%H3_VIVADO_BAT%" -mode batch -source h3_fpga\scripts\build_pynq_z2.tcl
exit /b %ERRORLEVEL%
