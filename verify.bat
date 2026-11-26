@echo off
setlocal
cd /d "%~dp0"
set "QA_READONLY=1"

set "GODOT=%CD%\..\..\tools\godot\Godot_v4.7.2-stable_win64_console.exe"
if not exist "%GODOT%" set "GODOT=%USERPROFILE%\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"

if not exist "%GODOT%" (
    echo Godot console not found.
    echo Edit the GODOT path in this file.
    pause
    exit /b 1
)

echo Importing project...
"%GODOT%" --headless --import --path "%CD%"
echo.
echo Running 30s headless check...
"%GODOT%" --headless --path "%CD%" res://main.tscn --fixed-fps 60 --quit-after 1800
echo.
echo Exit code: %ERRORLEVEL%
pause
