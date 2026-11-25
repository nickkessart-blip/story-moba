class_name AbilityRuntime
extends RefCounted
## Живое состояние способности: ссылка на данные + оставшийся кулдаун.

var def: AbilityDef
var cooldown_left := 0.0


func _init(definition: AbilityDef) -> void:
	def = definition


func tick(delta: float) -> void:
	if cooldown_left > 0.0:
		cooldown_left = maxf(cooldown_left - delta, 0.0)


func is_ready() -> bool:
	return cooldown_left <= 0.0


func start() -> void:
	cooldown_left = def.cooldown
