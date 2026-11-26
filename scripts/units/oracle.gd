class_name Oracle
extends Unit
## Второй босс: дальний бой и метки по площади. Учит выходить из телеграфа.

const VISUAL := preload("res://scenes/units/boss_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")
const MARK_RADIUS := 3.0
const MARK_DAMAGE := 80.0
const MARK_INTERVAL := 5.0

var _retarget := 0.0
var _mark_cd := 4.0


func _ready() -> void:
	max_hp = 1800.0
	move_speed = 2.4
	attack_range = 10.0
	attack_damage = 50.0
	attack_interval = 1.6
	body_height = 2.2
	body_radius = 0.7
	xp_reward = 500.0
	visual_scene = VISUAL
	super._ready()
	if visual_root:
		visual_root.scale = Vector3(0.92, 0.92, 0.92)
	hover_height = 0.22
	_attack_style = 1
	Silhouette.build_boss(visual_root, body_color, "oracle")
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	_add_aura(Color(0.78, 0.42, 1.0, 0.3), 1.3)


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

	_mark_cd -= delta
	if _mark_cd <= 0.0:
		_mark_cd = MARK_INTERVAL
		var point: Vector3 = global_position
		if target != null and is_instance_valid(target):
			point = target.global_position
		_mark(point)


func _perform_attack(victim: Unit) -> void:
	var dir := victim.global_position - global_position
	dir.y = 0.0
	if dir.length() < 0.01:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var p := Projectile.new()
	p.team = team
	p.damage = attack_damage
	p.speed = 20.0
	p.radius = 0.3
	p.direction = dir
	p.owner_unit = self
	get_parent().add_child(p)
	p.global_position = global_position + Vector3(0.0, 1.8, 0.0) + dir * 0.8


func _mark(point: Vector3) -> void:
	_play_attack_anim()
	Fx.ring(get_parent(), point, MARK_RADIUS, Color(0.8, 0.4, 1.0), 1.2)
	await get_tree().create_timer(1.2).timeout
	if not alive or not is_inside_tree():
		return
	Fx.impact_ring(get_parent(), point, MARK_RADIUS * 0.7, Color(0.85, 0.45, 1.0), 0.28)
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(point) <= MARK_RADIUS:
				u.take_damage(MARK_DAMAGE, self)
