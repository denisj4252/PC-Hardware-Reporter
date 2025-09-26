@echo off
setlocal EnableExtensions

set "SCRIPT_DIR=%~dp0"
set "PS_SCRIPT=%SCRIPT_DIR%generate_hardware_report.ps1"

if not exist "%PS_SCRIPT%" (
    echo [Error] Required script not found: "%PS_SCRIPT%"
    exit /b 1
)

set "OUTPUT="
set "OPEN_FLAG="

:parse_args
if "%~1"=="" goto :after_parse
if /I "%~1"=="--open" (
    set "OPEN_FLAG=1"
    shift
    goto :parse_args
)
if /I "%~1"=="-open" (
    set "OPEN_FLAG=1"
    shift
    goto :parse_args
)
if not defined OUTPUT (
    set "OUTPUT=%~1"
    shift
    goto :parse_args
)

echo [Error] Unknown or duplicate argument: %1
exit /b 1

:after_parse
if not defined OUTPUT set "OUTPUT=%SCRIPT_DIR%pc_hardware_report.html"

for %%I in ("%OUTPUT%") do set "OUTPUT=%%~fI"

echo Generating hardware report...

set "POWERSHELL_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%POWERSHELL_EXE%" set "POWERSHELL_EXE=powershell.exe"

if defined OPEN_FLAG (
    "%POWERSHELL_EXE%" -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" -OutputPath "%OUTPUT%" -Open
) else (
    "%POWERSHELL_EXE%" -NoProfile -ExecutionPolicy Bypass -File "%PS_SCRIPT%" -OutputPath "%OUTPUT%"
)

if errorlevel 1 (
    echo [Error] Failed to generate the hardware report.
    exit /b 1
)

echo [Done] Report saved to "%OUTPUT%"
exit /b 0
