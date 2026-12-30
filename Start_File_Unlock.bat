@echo off
setlocal
chcp 65001 >nul
title File Unlock Tool - star white

rem Author: star white
rem Keep this launcher, file_unlock.ps1, file_unlock.py and pdf_unlock_key.ico together.
set "PS_EXE=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
set "SCRIPT=%~dp0file_unlock.ps1"

if not exist "%PS_EXE%" (
    echo [ERROR] Windows PowerShell 5.1 was not found.
    goto END
)
if not exist "%SCRIPT%" (
    echo [ERROR] Cannot find file_unlock.ps1.
    echo Please extract the complete ZIP package before running this file.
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
