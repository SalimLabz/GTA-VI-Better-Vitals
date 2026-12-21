@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\Manage-Better-Vitals.ps1" -Action Uninstall
set "RESULT=%ERRORLEVEL%"
echo.
pause
exit /b %RESULT%
