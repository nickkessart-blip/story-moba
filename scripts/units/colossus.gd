class_name Colossus
extends Unit
## Третий босс: медленный, много HP, раз в 7 секунд делает рывок по метке.

const VISUAL := preload("res://scenes/units/boss_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")

var _retarget := 0.0
var _charge_cd := 4.0


func _ready() -> void:
	max_hp = 2400.0
	move_speed = 2.0
	attack_range = 2.8
	attack_damage = 55.0
	attack_interval = 1.5
	body_height = 2.9
	body_radius = 0.95
	body_color = Color(0.45, 0.5, 0.62)
	xp_reward = 600.0
	visual_scene = VISUAL
	super._ready()
	if visual_root:
		visual_root.scale = Vector3(1.22, 1.22, 1.22)
	Silhouette.build_boss(visual_root, body_color, "colossus")
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	_add_aura(Color(0.62, 0.88, 1.0, 0.3), 1.9)
	if EventBus.has_signal("boss_engaged"):
		EventBus.boss_engaged.emit("Колосс")
	Sfx.play("roar")


func _tick_ai(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = 0.3
		target = Targeting.nearest_enemy(self, team, 14.0)

	if target != null and is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) > attack_range:
			_move_toward(target.global_position)
		else:
			velocity = Vector3.ZERO
			do_attack()

	_charge_cd -= delta
	if _charge_cd <= 0.0 and target != null and is_instance_valid(target) and target.alive:
		_charge_cd = 7.0
		_charge(target.global_position)


func _charge(point: Vector3) -> void:
	var landing := point
	var offset := landing - global_position
	offset.y = 0.0
	if offset.length() > 7.0:
		landing = global_position + offset.normalized() * 7.0
	landing.y = 0.0
	_play_slam_anim(0.8)
	Fx.ring(get_parent(), landing, 3.0, Color(0.7, 0.8, 1.0), 0.8)
	await get_tree().create_timer(0.8).timeout
	if not alive or not is_inside_tree():
		return
	global_position = landing
	Fx.impact_ring(get_parent(), landing, 3.0, Color(0.85, 0.9, 1.0), 0.3)
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(landing) <= 3.0:
				u.take_damage(90.0, self)
