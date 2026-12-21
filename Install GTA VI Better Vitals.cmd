@echo off
setlocal
title GTA VI Better Vitals - Install
color 07
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Manage-Better-Vitals.ps1" -Action Install
set "RESULT=%ERRORLEVEL%"
echo.
echo   Press any key to close this window.
pause >nul
exit /b %RESULT%
