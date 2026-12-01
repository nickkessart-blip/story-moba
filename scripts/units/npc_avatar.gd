class_name NpcAvatar
extends HeroAvatar
## Анимированный NPC на той же CC0-базе, что герои (Quaternius + UAL1).
## Не требует Unit: играет Idle и слегка «дышит», пока с ним говорят.

var _alive_t := 0.0


func setup(npc_id: String, overrides := {}) -> bool:
	if not build(npc_id, 0, overrides):
		return false
	if ap != null:
		ap.play("Idle", 0.0)
		ap.speed_scale = 0.85
	set_process(true)
	return true


func _process(delta: float) -> void:
	_alive_t += delta
	if ap == null:
		return
	if ap.current_animation == "":
		ap.play("Idle", 0.0)
	# Лёгкое покачивание, чтобы NPC не выглядел статуей.
	rotation.y = sin(_alive_t * 0.35) * 0.06
