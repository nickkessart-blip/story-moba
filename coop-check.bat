@echo off
setlocal
cd /d "%~dp0"

set "PS=powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0coop-check.ps1" -Seconds %1"
if "%~1"=="" set "PS=powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0coop-check.ps1""

%PS%
echo.
echo Exit code: %ERRORLEVEL%
pause
