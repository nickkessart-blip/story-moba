param(
	[int]$Seconds = 12,
	[string]$GodotConsole = 'C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
)

# Петлевая проверка коопа: headless-хост + headless-клиент на 127.0.0.1.
# Ловит регрессии снапшотов/реконсиляции, но НЕ заменяет LAN-тест на двух машинах.
# Пример: .\coop-check.ps1 -Seconds 12

$project = $PSScriptRoot
$ErrorActionPreference = 'Stop'
$env:QA_READONLY = '1'

if (-not (Test-Path $GodotConsole)) {
	$GodotConsole = Join-Path $env:USERPROFILE 'Desktop\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe'
}
if (-not (Test-Path $GodotConsole)) {
	Write-Host 'Godot console not found. Edit -GodotConsole.'
	exit 1
}

$logs = Join-Path $project 'logs'
New-Item -ItemType Directory -Force -Path $logs | Out-Null
$hostLog = Join-Path $logs 'coop-host.log'
$clientLog = Join-Path $logs 'coop-client.log'
foreach ($f in @($hostLog, "$hostLog.err", $clientLog, "$clientLog.err")) {
	Remove-Item $f -ErrorAction SilentlyContinue
}

& $GodotConsole --headless --import --path $project | Out-Null
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$oldSeconds = $env:COOP_SECONDS
$oldCoop = $env:COOP
$env:COOP_SECONDS = "$Seconds"

Write-Host "Starting headless host ($Seconds s)..."
$env:COOP = 'host'
$hostProc = Start-Process -FilePath $GodotConsole -PassThru -NoNewWindow `
	-ArgumentList @('--headless', '--path', $project, 'res://main.tscn') `
	-RedirectStandardOutput $hostLog -RedirectStandardError "$hostLog.err"
Start-Sleep -Milliseconds 1200

Write-Host 'Starting headless client...'
$env:COOP = 'join'
$clientProc = Start-Process -FilePath $GodotConsole -PassThru -NoNewWindow `
	-ArgumentList @('--headless', '--path', $project, 'res://menu.tscn') `
	-RedirectStandardOutput $clientLog -RedirectStandardError "$clientLog.err"

$env:COOP = $oldCoop
$env:COOP_SECONDS = $oldSeconds

$clientOk = $clientProc.WaitForExit(($Seconds + 40) * 1000)
if (-not $clientOk) {
	Write-Host 'FAIL: client did not exit (timeout)'
	Stop-Process -Id $clientProc.Id -Force -ErrorAction SilentlyContinue
	Stop-Process -Id $hostProc.Id -Force -ErrorAction SilentlyContinue
	exit 1
}
$clientProc.WaitForExit()

[void]$hostProc.WaitForExit(($Seconds + 30) * 1000)
if (-not $hostProc.HasExited) {
	Stop-Process -Id $hostProc.Id -Force -ErrorAction SilentlyContinue
}

$clientText = (Get-Content $clientLog -Raw -ErrorAction SilentlyContinue) + "`n" +
	(Get-Content "$clientLog.err" -Raw -ErrorAction SilentlyContinue)
$hostText = (Get-Content $hostLog -Raw -ErrorAction SilentlyContinue) + "`n" +
	(Get-Content "$hostLog.err" -Raw -ErrorAction SilentlyContinue)

$problems = @()
if ($clientText -notmatch 'COOP_CHECK PASS') { $problems += 'no COOP_CHECK PASS' }
if ($clientText -match 'SCRIPT ERROR') { $problems += 'script error (client)' }
if ($hostText -match 'SCRIPT ERROR') { $problems += 'script error (host)' }
if ($hostText -notmatch 'NET peer joined') { $problems += 'host saw no peer' }
if ($env:COOP_GEAR_TEST -eq '1') {
	if ($hostText -notmatch 'GEAR_TEST host broadcast') { $problems += 'host did not broadcast gear' }
	if ($clientText -notmatch 'GEAR_TEST client received') { $problems += 'client did not receive gear' }
}

$checkLine = [regex]::Match($clientText, 'COOP_CHECK[^\r\n]*').Value
$hostLine = [regex]::Match($hostText, 'COOP_HOST[^\r\n]*').Value
if ($checkLine -eq '') { $checkLine = 'COOP_CHECK missing' }
if ($hostLine -eq '') { $hostLine = 'COOP_HOST missing' }
Write-Host $checkLine
Write-Host $hostLine

if ($problems.Count -gt 0) {
	Write-Host ('FAIL: ' + ($problems -join '; '))
	Write-Host "Logs: $logs"
	exit 1
}

Write-Host 'COOP PASS'
Remove-Item "$hostLog.err", "$clientLog.err" -ErrorAction SilentlyContinue
exit 0
