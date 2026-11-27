param(
    [string]$Out = "docs/models/kenta_parts_engine.png",
    [string]$Godot = "C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64.exe",
    [string]$Delay = "5"
)

# Capture Kenta in the actual game camera (prologue, no intro).
$root = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path
$env:MISSION = "prologue"
$env:HERO = "kenta"
$env:NO_INTRO = "1"
$env:CAPTURE = (Join-Path $root $Out)
$env:CAPTURE_DELAY = $Delay
$env:CAPTURE_KEEP = ""
if (Test-Path $env:CAPTURE) { Remove-Item $env:CAPTURE -Force }
Write-Host "capture -> $env:CAPTURE"
$p = Start-Process -FilePath $Godot -ArgumentList '--audio-driver','Dummy','--path',$root,'res://main.tscn' -PassThru -Wait
Write-Host "godot exit $($p.ExitCode)"
if (Test-Path $env:CAPTURE) { Write-Host "saved $((Get-Item $env:CAPTURE).Length) bytes" }
