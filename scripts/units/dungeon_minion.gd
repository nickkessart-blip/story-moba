class_name DungeonMinion
extends Minion
## Подземный/пещерный враг из Kenney Graveyard: skeleton / zombie / vampire / keeper / ghost.
## Свои HP/урон/скорость/размер; тело — NodeAvatar вместо процедурного Minion.

const DIR := "res://assets_src/thirdparty/dungeon/"
const CAVE_DIR := "res://assets_src/thirdparty/cave/graveyard/"
const MODELS := {
	"skeleton": DIR + "character-skeleton.glb",
	"zombie": DIR + "character-zombie.glb",
	"vampire": DIR + "character-vampire.glb",
	"keeper": DIR + "character-keeper.glb",
	"ghost": CAVE_DIR + "character-ghost.glb",
}
const TINTS := {
	"skeleton": Color(0.80, 0.82, 0.77),
	"zombie": Color(0.64, 0.78, 0.56),
	"vampire": Color(0.88, 0.62, 0.70),
	"keeper": Color(0.82, 0.78, 0.68),
	"ghost": Color(0.58, 0.86, 0.94),
}

var kind := "skeleton"
var display_name := ""
var _slam_cd := 3.0
var _slam_radius := 4.6
var _slam_damage := 95.0
var _slam_interval := 6.5
var _telegraph := 1.0
var _boss_mode := false


func _ready() -> void:
	use_custom_visual = true
	_apply_kind_stats()
	tier = maxf(tier, 1.0)
	body_color = Color.WHITE
	xp_reward = _xp
	super._ready()
	if _boss_mode:
		add_to_group("boss")
		if EventBus.has_signal("boss_engaged"):
			EventBus.boss_engaged.emit(display_name)
		Sfx.play("roar")


## Статы до super._ready(): тело/коллизия/HP-бар строятся уже по ним.
var _xp := 30.0


func _apply_kind_stats() -> void:
	match kind:
		"zombie":
			display_name = "Утопленник"
			max_hp = 240.0
			move_speed = 2.5
			attack_range = 1.8
			attack_damage = 14.0
			attack_interval = 1.25
			body_height = 1.85
			body_radius = 0.34
			_xp = 45.0
		"vampire":
			display_name = "Кровавый вампир"
			max_hp = 720.0
			move_speed = 4.3
			attack_range = 2.1
			attack_damage = 24.0
			attack_interval = 0.9
			body_height = 2.05
			body_radius = 0.42
			_xp = 170.0
			# Элита/босс — тот же kind, отличаются tier. Новый kind не нужен.
			if tier > 1.01:
				max_hp *= pow(tier, 1.7)
				attack_damage *= 1.0 + (tier - 1.0) * 0.35
				_xp *= tier
			if tier >= 1.85:
				_boss_mode = true
				display_name = "Пепельный барон"
				max_hp = maxf(max_hp, 2600.0)
				move_speed = 2.8
				attack_range = 2.6
				attack_interval = 1.2
				body_height = 2.55
				body_radius = 0.62
				_slam_radius = 4.8
				_slam_damage = 36.0
				_slam_interval = 7.0
				_telegraph = 1.1
		"keeper":
			display_name = "Хранитель катакомб"
			max_hp = 2600.0
			move_speed = 2.6
			attack_range = 2.9
			attack_damage = 42.0
			attack_interval = 1.35
			body_height = 2.7
			body_radius = 0.82
			_xp = 620.0
			_boss_mode = true
			# Элита цитадели (tier 1.2) крепче обычного хранителя, а финальный
			# tier 2.0 — «Хранитель цитадели». Катакомбы остаются tier 1.0.
			if tier > 1.01:
				max_hp *= 1.0 + (tier - 1.0) * 0.9
				attack_damage *= 1.0 + (tier - 1.0) * 0.3
				_xp *= tier
			if tier >= 1.9:
				display_name = "Хранитель цитадели"
				max_hp = maxf(max_hp, 4200.0)
				body_height = 2.95
				body_radius = 0.92
				_slam_radius = 5.4
				_slam_damage = 46.0
				_slam_interval = 6.5
		"ghost":
			display_name = "Призрак"
			max_hp = 110.0
			move_speed = 3.0
			attack_range = 1.9
			attack_damage = 12.0
			attack_interval = 1.0
			body_height = 1.80
			body_radius = 0.38
			_xp = 40.0
			# Элита/босс — тот же kind, отличаются tier. Новый kind не нужен.
			if tier > 1.01:
				max_hp *= pow(tier, 1.6)
				attack_damage *= 1.0 + (tier - 1.0) * 0.35
				_xp *= tier
			if tier >= 2.0:
				_boss_mode = true
				display_name = "Утопленный патриарх"
				max_hp = maxf(max_hp, 1800.0)
				move_speed = 2.6
				attack_range = 2.2
				attack_interval = 1.25
				body_height = 2.55
				body_radius = 0.62
				_slam_radius = 5.0
				_slam_damage = 34.0
				_slam_interval = 7.0
				_telegraph = 1.1
		_:
			display_name = "Скелет"
			max_hp = 155.0
			move_speed = 3.2
			attack_range = 1.7
			attack_damage = 10.0
			attack_interval = 1.0
			body_height = 1.72
			body_radius = 0.30
			_xp = 34.0


## Никакого процедурного build_minion: только glTF-аватар.
func _build_visuals() -> void:
	var avatar := NodeAvatar.new()
	avatar.name = "NodeAvatar"
	avatar.model_path = String(MODELS.get(kind, MODELS["skeleton"]))
	avatar.target_height = body_height
	avatar.tint = TINTS.get(kind, Color.WHITE)
	avatar.autoplay = "idle"
	_pose_root.add_child(avatar)
	if kind == "ghost":
		_make_ghostly(avatar)


## Призрак полупрозрачный: один общий alpha-материал поверх cel-текстуры.
## cel-шейдер проекта непрозрачный, поэтому здесь отдельный материал только для ghost.
static var _ghost_mat: StandardMaterial3D = null


func _make_ghostly(avatar: Node3D) -> void:
	var model := avatar.get_node_or_null("Model")
	if model == null:
		return
	if _ghost_mat == null:
		_ghost_mat = StandardMaterial3D.new()
		_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_ghost_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_ghost_mat.albedo_color = Color(0.62, 0.90, 1.0, 0.72)
		_ghost_mat.emission_enabled = true
		_ghost_mat.emission = Color(0.08, 0.30, 0.40)
		_ghost_mat.emission_energy_multiplier = 0.28
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var mi := n as MeshInstance3D
		if mi != null and mi.mesh != null:
			if _ghost_mat.albedo_texture == null:
				for s in mi.mesh.get_surface_count():
					var src := mi.mesh.surface_get_material(s)
					if src is BaseMaterial3D and (src as BaseMaterial3D).albedo_texture != null:
						_ghost_mat.albedo_texture = (src as BaseMaterial3D).albedo_texture
						break
			for s in mi.mesh.get_surface_count():
				mi.set_surface_override_material(s, _ghost_mat)
		for c in n.get_children():
			stack.append(c)


func _tick_ai(delta: float) -> void:
	super._tick_ai(delta)
	if not alive:
		return
	if kind != "keeper" and not _boss_mode:
		return
	_slam_cd -= delta
	if _slam_cd <= 0.0:
		_slam_cd = _slam_interval
		_slam()


## Призрачное касание накладывает короткий «страх» — замедление.
func _perform_attack(victim: Unit) -> void:
	super._perform_attack(victim)
	if kind == "ghost" and victim is Hero and victim.alive:
		(victim as Hero)._apply_slow(victim, 0.22, 1.4)
		Fx.ring(get_parent(), victim.global_position, 1.2, Color(0.42, 0.82, 1.0, 0.35), 0.35)


## Телеграф как у босса: кольцо, затем урон по площади.
func _slam() -> void:
	var ring_color := Color(0.32, 0.76, 1.0) if kind == "ghost" else Color(1.0, 0.28, 0.2)
	var burst_color := Color(0.48, 0.92, 1.0) if kind == "ghost" else Color(1.0, 0.42, 0.2)
	_play_slam_anim(_telegraph)
	Fx.ring(get_parent(), global_position, _slam_radius, ring_color, _telegraph)
	await get_tree().create_timer(_telegraph).timeout
	if not alive or not is_inside_tree():
		return
	Fx.impact_ring(get_parent(), global_position, _slam_radius * 0.85, burst_color, 0.32)
	for n in get_tree().get_nodes_in_group("units"):
		if n is Unit:
			var u := n as Unit
			if u.alive and u.team != team and u.global_position.distance_to(global_position) <= _slam_radius:
				u.take_damage(_slam_damage, self)
