@echo off
setlocal
chcp 65001 >nul
title PDF Unlock Tool - star white

rem Author: star white
rem Keep this launcher and unlock_pdf.ps1 in the same folder.

set "PS_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "SCRIPT=%~dp0unlock_pdf.ps1"

if not exist "%PS_EXE%" (
    echo [ERROR] Windows PowerShell 5.1 was not found.
    goto END
)

if not exist "%SCRIPT%" (
    echo [ERROR] Cannot find unlock_pdf.ps1.
    echo Please extract all project files into the same folder.
    goto END
)

"%PS_EXE%" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%SCRIPT%"
set "RESULT=%ERRORLEVEL%"
if not "%RESULT%"=="0" (
    echo.
    echo [INFO] The tool exited with code %RESULT%.
)

:END
echo.
echo Press any key to close this window.
pause >nul
endlocal
