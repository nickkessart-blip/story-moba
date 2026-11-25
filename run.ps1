param(
	[switch]$Editor,
	[string]$Scene = '',
	[string]$Godot = 'C:\Users\user\tools\godot\Godot_v4.7.2-stable_win64.exe'
)

# Запуск проекта. -Editor открывает редактор, -Scene запускает конкретную сцену.
# Пример: .\run.ps1 -Scene res://main.tscn

$project = $PSScriptRoot
$godotArgs = @('--path', $project)
if ($Editor) {
	$godotArgs += '--editor'
}
if ($Scene -ne '') {
	$godotArgs += $Scene
}

& $Godot @godotArgs
