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
	body_height = 1.25
	body_radius = 0.8
	body_color = Color(0.95, 0.8, 0.35)
	xp_reward = 0.0
	visual_scene = VISUAL
	super._ready()
	collision_mask = 0
	if visual_root:
		visual_root.scale = Vector3(1.5, 1.5, 1.5)
	hover_height = 0.05
	Silhouette.build_escort(visual_root, body_color)
	var bb := BBModel.load_model("res://assets_src/models/props/escort_cart.bbmodel", 1.0)
	if bb != null:
		var old := visual_root.find_child("Silhouette", true, false)
		if old != null:
			old.visible = false
		bb.scale = Vector3(0.42, 0.42, 0.42)
		# Корневая группа модели уже разворачивает нос в +Z (по ходу движения),
		# а Unit доворачивает visual_root по вектору скорости.
		bb.rotation.y = 0.0
		visual_root.add_child(bb)
		EnvKit.bb_glow(self, Vector3.ZERO, Color(1.0, 0.72, 0.30), 0.95, 0.60, 4.2, 0.85)
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	_add_aura(Color(1.0, 0.8, 0.35, 0.32), 0.95)


func _tick_ai(_delta: float) -> void:
	if OS.get_environment("ESCORT_DEBUG") == "1" and Engine.get_physics_frames() % 60 == 0:
		var vroot_vis := visual_root.visible if visual_root != null else false
		var kids := visual_root.get_child_count() if visual_root != null else -1
		var cam := get_viewport().get_camera_3d()
		var cam_pos := cam.global_position if cam != null else Vector3.ZERO
		print("ESCORT_DBG t=%d pos=%s gscale=%s anim=%s parent=%s vis=%s vroot=%s kids=%d cam=%s" % [
			Engine.get_physics_frames() / 60, global_position, global_scale,
			_anim_root.scale if _anim_root != null else Vector3.ZERO,
			get_parent().name if get_parent() != null else "?",
			is_visible_in_tree(), vroot_vis, kids, cam_pos
		])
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
