class_name EscortUnit
extends Unit
## Союзный объект для миссии-эскорта: идёт по точкам и сообщает о прибытии.

signal arrived

const VISUAL := preload("res://scenes/units/minion_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")

var path: Array[Vector3] = []
var path_index := 0


func _ready() -> void:
	max_hp = 1400.0
	move_speed = 2.2
	attack_range = 0.0
	attack_damage = 0.0
	attack_interval = 99.0
	body_height = 1.4
	body_radius = 0.5
	body_color = Color(0.95, 0.8, 0.35)
	xp_reward = 0.0
	visual_scene = VISUAL
	super._ready()
	collision_mask = 0
	if visual_root:
		visual_root.scale = Vector3(1.5, 1.5, 1.5)
	hover_height = 0.05
	Silhouette.build_escort(visual_root, body_color)
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	_add_aura(Color(1.0, 0.8, 0.35, 0.32), 0.95)


func _tick_ai(_delta: float) -> void:
	if path_index >= path.size():
		velocity = Vector3.ZERO
		return
	var point := path[path_index]
	if global_position.distance_to(point) <= 0.8:
		path_index += 1
		if path_index >= path.size():
			arrived.emit()
		return
	_move_toward(point)
