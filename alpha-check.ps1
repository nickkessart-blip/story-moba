param(
	[int]$Frames = 1800,
	[string]$GodotConsole = 'C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
)

# Полный проход всех миссий в headless с QA_AUTO: авто-убийство врагов/башен,
# сокращённый hold, автозавершение эскорта. Проверяет этапы, награды, финал.
# Запуск: .\alpha-check.ps1 -Frames 1800

$project = $PSScriptRoot
$ErrorActionPreference = 'Stop'
if (-not (Test-Path $GodotConsole)) {
	$GodotConsole = Join-Path $env:USERPROFILE 'Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
}
if (-not (Test-Path $GodotConsole)) {
	Write-Host 'Godot console not found. Edit -GodotConsole.'
	exit 1
}

$logs = Join-Path $project 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$env:QA_READONLY = '1'
$env:QA_AUTO = '1'
$env:NO_INTRO = '1'

	$missions = @('prologue', 'tutorial', 'defense', 'escort', 'siege', 'warden', 'oracle', 'ritual', 'colossus', 'catacombs', 'sunken_cave', 'ash_village', 'citadel')
$failed = @()
foreach ($m in $missions) {
	$env:MISSION = $m
	$log = Join-Path $logs "alpha-$m.log"
	& $GodotConsole --headless --path $project res://main.tscn --fixed-fps 60 --quit-after $Frames *> $log
	$text = Get-Content $log -Raw
	$ok = $text -match 'ENCOUNTER finished'
	$errors = ([regex]::Matches($text, 'SCRIPT ERROR|ERROR:')).Count
	if (-not $ok -or $errors -gt 0) {
		$failed += "$m (finish=$ok errors=$errors)"
	}
	Write-Host ("{0,-10} finish={1} errors={2}" -f $m, $ok, $errors)
}

if ($failed.Count -gt 0) {
	Write-Host ('ALPHA_CHECK FAIL: ' + ($failed -join ', '))
	exit 1
}
Write-Host 'ALPHA_CHECK PASS: all missions finished'
