@echo off
rem Program PYNQ-Z2 through Vivado Hardware Manager. Called by WSL2 launcher.
rem Arguments: <absolute-bitstream-path> <device-pattern>
setlocal EnableExtensions

if "%~1"=="" (
    echo ERROR: missing bitstream argument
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
if not exist "%~1" (
    echo ERROR: bitstream missing: %~1
    exit /b 2
)

rem The installed 2021.2 settings script expects the old G:\xilinx root.
if not exist G:\xilinx\Vivado\2021.2\bin\vivado.bat subst G: E:\Xilinx
cd /d "%H3_WINDOWS_ROOT%" || exit /b 2
call "%H3_VIVADO_SETTINGS_BAT%" || exit /b %ERRORLEVEL%

if /I "%~3"=="dry-run" (
    call "%H3_VIVADO_BAT%" -version
    exit /b %ERRORLEVEL%
)

call "%H3_VIVADO_BAT%" -mode batch -source h3_fpga\scripts\program_pynq_z2.tcl -tclargs "%~1" "%~2"
exit /b %ERRORLEVEL%
