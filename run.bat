@echo off
setlocal
cd /d "%~dp0"

set "GODOT=%CD%\..\..\tools\godot\Godot_v4.7.2-stable_win64.exe"
if not exist "%GODOT%" set "GODOT=%USERPROFILE%\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe"

if not exist "%GODOT%" (
    echo Godot not found.
    echo Looked in:
    echo   %CD%\..\..\tools\godot\Godot_v4.7.2-stable_win64.exe
    echo   %USERPROFILE%\Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe
    echo Edit the GODOT path in this file.
    pause
    exit /b 1
)

"%GODOT%" --path "%CD%" %*
if errorlevel 1 pause
