class_name Dummy
extends Unit
## Манекен для обучения: не двигается, не бьёт, много HP.

const VISUAL := preload("res://scenes/units/minion_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")


func _ready() -> void:
	max_hp = 500.0
	move_speed = 0.0
	attack_range = 0.0
	attack_damage = 0.0
	attack_interval = 99.0
	body_height = 1.1
	body_radius = 0.4
	body_color = Color(0.62, 0.62, 0.68)
	xp_reward = 20.0
	visual_scene = VISUAL
	super._ready()
	if visual_root:
		visual_root.scale = Vector3(1.2, 1.2, 1.2)
	Silhouette.build_dummy(visual_root, body_color)
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()


func _tick_ai(_delta: float) -> void:
	velocity = Vector3.ZERO
