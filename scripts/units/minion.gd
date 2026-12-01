class_name Minion
extends Unit
## Крип: идёт по точкам линии, бьёт ближайшего врага, иначе продолжает путь.

var path: Array[Vector3] = []
var path_index := 0
var _retarget := 0.0

@export var tier: float = 1.0
## Подклассы на glTF-аватаре (DungeonMinion) сами задают статы и тело.
@export var use_custom_visual: bool = false

const VISUAL := preload("res://scenes/units/minion_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")


func _ready() -> void:
	var s := sqrt(tier)
	if not use_custom_visual:
		max_hp = 130.0 * tier
		move_speed = 3.2
		attack_range = 1.7 * s
		attack_damage = 9.0 * tier
		attack_interval = 1.1
		body_height = 0.9 * s
		body_radius = 0.3 * s
		xp_reward = 30.0 * tier
		visual_scene = VISUAL
	super._ready()
	if visual_root:
		visual_root.scale = Vector3(s, s, s)
	if not use_custom_visual:
		Silhouette.build_minion(visual_root, body_color, tier)
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()


func _tick_ai(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = 0.25
		target = Targeting.nearest_enemy(self, team, 5.5)

	if target != null and is_instance_valid(target) and target.alive:
		if global_position.distance_to(target.global_position) > attack_range:
			_move_toward(target.global_position)
		else:
			velocity = Vector3.ZERO
			do_attack()
		return

	_follow_path()


func _follow_path() -> void:
	if path_index >= path.size():
		velocity = Vector3.ZERO
		return
	var point := path[path_index]
	if global_position.distance_to(point) <= 0.6:
		path_index += 1
		return
	_move_toward(point)
