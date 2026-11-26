class_name Boss
extends Unit
## Босс: медленный, живучий, раз в 6 секунд бьёт по площади с телеграфом.
## Телеграф — кольцо на земле; урон приходит через 1 секунду.

@export var slam_radius := 4.5
@export var slam_damage := 80.0
@export var slam_interval := 6.0
@export var telegraph_time := 1.15
@export var display_name := "Страж"

var _retarget := 0.0
var _slam_cd := 3.0

const VISUAL := preload("res://scenes/units/boss_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")


func _ready() -> void:
	max_hp = 1600.0
	move_speed = 2.7
	attack_range = 2.6
	attack_damage = 40.0
	attack_interval = 1.4
	body_height = 2.4
	body_radius = 0.8
	xp_reward = 450.0
	visual_scene = VISUAL
	super._ready()
	Silhouette.build_boss(visual_root, body_color, "boss")
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	# Сигнал добавляет UI-агент; проверка не даёт упасть, если он ещё не подключён.
	if EventBus.has_signal("boss_engaged"):
		EventBus.boss_engaged.emit(display_name)
	Sfx.play("roar")


func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = body_height
	shape.shape = cap
	shape.position.y = body_height * 0.5
	add_child(shape)


func _build_visuals() -> void:
	var torso := MeshInstance3D.new()
	torso.name = "Torso"
	var bm := BoxMesh.new()
	bm.size = Vector3(1.3, 1.7, 0.95)
	torso.mesh = bm
	torso.position.y = 1.1
	torso.material_override = MatLib.solid(body_color)
	_pose_root.add_child(torso)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var sm := SphereMesh.new()
	sm.radius = 0.42
	sm.height = 0.84
	head.mesh = sm
	head.position.y = 2.15
	head.material_override = MatLib.solid(body_color.lightened(0.2))
	_pose_root.add_child(head)

	for side in [-1.0, 1.0]:
		var horn := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.18, 0.45, 0.18)
		horn.mesh = hm
		horn.position = Vector3(0.3 * side, 2.45, 0.0)
		horn.rotation_degrees = Vector3(0.0, 0.0, -18.0 * side)
		horn.material_override = MatLib.solid(Color(0.95, 0.9, 0.75))
		_pose_root.add_child(horn)


func _tick_ai(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = 0.3
		target = Targeting.nearest_enemy(self, team, 12.0)

	if target != null and is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) > attack_range:
			_move_toward(target.global_position)
		else:
			velocity = Vector3.ZERO
			do_attack()
	else:
		_move_toward(Vector3(-15.0, 0.0, 0.0))

	_slam_cd -= delta
	if _slam_cd <= 0.0:
		_slam_cd = slam_interval
		_slam()


func _slam() -> void:
	_play_slam_anim(telegraph_time)
	Fx.ring(get_parent(), global_position, slam_radius, Color(1.0, 0.3, 0.2), telegraph_time)
	await get_tree().create_timer(telegraph_time).timeout
	if not alive or not is_inside_tree():
		return
	Fx.impact_ring(get_parent(), global_position, slam_radius * 0.85, Color(1.0, 0.42, 0.2), 0.32)
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(global_position) <= slam_radius:
				u.take_damage(slam_damage, self)
