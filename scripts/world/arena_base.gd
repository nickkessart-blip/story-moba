extends Node3D
## Базовая арена: применяет cel-материалы и окружение даже вне main.tscn
## (например, в boss_gym), чтобы редактор/гимназия не показывали старые PBR-заглушки.

func _ready() -> void:
	var we := find_child("WorldEnvironment", true, false) as WorldEnvironment
	if we != null:
		EnvKit.apply_environment(we, "arena")
	EnvKit.apply_lights(self, "arena")
	EnvKit.apply_base_style(self, "arena")
