param(
	[switch]$SkipImport,
	[int]$Frames = 1200,
	[string]$Scene = 'res://main.tscn',
	[string]$GodotConsole = 'C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64_console.exe'
)

# Headless-проверка: импорт классов + прогон сцены без окна.
# Ловит ошибки парсинга и рантайма, но НЕ проверяет рендер и ввод.
# По умолчанию гоняет игровую сцену, а не меню.

$project = $PSScriptRoot
$ErrorActionPreference = 'Stop'
$env:QA_READONLY = '1'

if (-not $SkipImport) {
	& $GodotConsole --headless --import --path $project
	if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

& $GodotConsole --headless --path $project $Scene --fixed-fps 60 --quit-after $Frames
exit $LASTEXITCODE
