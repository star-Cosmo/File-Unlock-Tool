@echo off
setlocal
set "NEW_LAUNCHER=%LOCALAPPDATA%\Programs\File-Unlock-Tool\Start_File_Unlock.bat"
if exist "%NEW_LAUNCHER%" (
    call "%NEW_LAUNCHER%"
    exit /b %ERRORLEVEL%
)
if exist "%~dp0Start_File_Unlock.bat" (
    call "%~dp0Start_File_Unlock.bat"
    exit /b %ERRORLEVEL%
)
echo File Unlock Tool has not been installed yet.
echo Please extract the latest package and run Start_File_Unlock.bat.
pause
endlocal
