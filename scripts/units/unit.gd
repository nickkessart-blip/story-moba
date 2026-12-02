class_name Unit
extends CharacterBody3D
## База для всех юнитов: HP, команда, атака, смерть.
## Визуал берётся из visual_scene (.tscn) либо строится примитивами как fallback.
## Анимация — только transform'ы: без Skeleton3D и без аллокаций в _process.

signal died(unit: Unit)

const HURT_TIME := 0.22
const FLASH_TIME := 0.08
const DEATH_TIME := 0.58
const SPAWN_TIME := 0.38
const DISSOLVE_SHADER := preload("res://assets/shaders/dissolve.gdshader")
const DISSOLVE_NOISE := preload("res://assets/textures/cel_stone.png")

@export var team: int = 0
@export var max_hp: float = 100.0
@export var max_mana: float = 0.0
@export var move_speed: float = 4.0
@export var attack_range: float = 1.8
@export var attack_damage: float = 10.0
@export var attack_interval: float = 1.0
@export var invulnerable: bool = false
@export var xp_reward: float = 0.0
@export var body_color: Color = Color.WHITE
@export var body_height: float = 1.6
@export var body_radius: float = 0.45
@export var visual_scene: PackedScene

var hp: float = 100.0
var mana: float = 0.0
var alive := true
var attack_cd := 0.0
var stun_t := 0.0
var _stun_fx: MeshInstance3D
var damage_taken_mult := 1.0
var _mark_t := 0.0
var _mark_source: Unit = null
var _mark_bonus := 0.0
var target: Unit = null
var visual_root: Node3D
var net_id := 0
var hover_height := 0.0
var lock_facing := false

var _bar: HealthBar3D
var _bar_hidden := false
var _anim_t := 0.0

# Обёртки визуала: yaw/подпрыгивание и squash/наклон.
var _anim_root: Node3D
var _pose_root: Node3D
var _ground_decal: MeshInstance3D
var _decal_scale := Vector3.ONE

# Закэшированные анимируемые узлы.
var _body_pivot: Node3D
var _torso: MeshInstance3D
var _head: MeshInstance3D
var _cloak: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _weapon_l: Node3D
var _weapon_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _knee_l: Node3D
var _knee_r: Node3D
var _foot_l: Node3D
var _foot_r: Node3D
var _elbow_l: Node3D
var _elbow_r: Node3D
var _base_rot: Dictionary = {}
var _base_scale: Dictionary = {}
var _base_pos: Dictionary = {}

var _meshes: Array[MeshInstance3D] = []
var _hurt_t := 0.0
var _flash_t := 0.0
var _flash_on := false

var _face_yaw := 0.0
var _gait := 0.0
var _walk_phase := 0.0
var _step_t := 0.0
var _last_anim_pos := Vector3.ZERO
var _observed_speed := 0.0
var _observed_step := Vector3.ZERO

var _attack_t := 0.0
var _attack_len := 0.0
var _attack_active := false
var _attack_k := 0.0
# Каст: отдельная поза (подъём рук/выброс), не путается с автоатакой.
var _cast_t := 0.0
var _cast_len := 0.0
var _cast_k := 0.0
var _cast_kind := 0
var _attack_lunge := 0.0
var _attack_recoil := 0.0
var _attack_style := 0  # 0 — ближний, 1 — дальний/каст
var _dual_attack := false

var _spawn_t := 0.0
var _spawn_dur := 0.0

var _dying := false
var _death_t := 0.0
var _death_mat: ShaderMaterial
var _death_saved: Dictionary = {}
var _death_ash := Color(0.4, 0.36, 0.33)
var _death_burst_done := false

var _slam_dur := 0.0
var _slam_t := 0.0
var _slam_struck := false
var _slam_recover := 0.0
var _slam_arm := 0.0

var _aura: MeshInstance3D
var _aura_mat: StandardMaterial3D
var _aura_radius := 0.0
var _aura_color := Color.WHITE


func _ready() -> void:
	if net_id == 0:
		net_id = Net.next_unit_id()
	Net.register_unit(self)
	hp = max_hp
	mana = max_mana
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	add_to_group("units")
	_build_collision()

	_anim_root = Node3D.new()
	_anim_root.name = "AnimRoot"
	add_child(_anim_root)
	_pose_root = Node3D.new()
	_pose_root.name = "PoseRoot"
	_anim_root.add_child(_pose_root)

	if visual_scene != null:
		var node := visual_scene.instantiate()
		if node is Node3D:
			visual_root = node
			_pose_root.add_child(visual_root)
			_apply_visual_tint(visual_root)
	if visual_root == null:
		_build_visuals()
		visual_root = _pose_root

	_add_ground_decal()
	_bar = HealthBar3D.new()
	add_child(_bar)
	_bar.position = Vector3(0.0, body_height + 0.55, 0.0)
	_bar.set_team_color(team)
	_bar.set_ratio(1.0)
	# Овертипы — общий экранный слой; 3D-бар остаётся для логики/запаса,
	# но прячется, пока активен Overtips. OVERTIPS_OFF=1 возвращает его.
	_bar_hidden = bool(Engine.get_meta("overtips_active", false))
	_bar.visible = not _bar_hidden
	if not (self is Hero):
		_bar.set_compact(true)

	_cache_rig()
	_start_spawn()
	call_deferred("_emit_spawn_ring")


func _process(delta: float) -> void:
	if _dying:
		_tick_death(delta)
		return
	if not alive or visual_root == null:
		return
	if stun_t > 0.0:
		stun_t = maxf(stun_t - delta, 0.0)
		if stun_t <= 0.0 and _stun_fx != null:
			_stun_fx.visible = false
	if _mark_t > 0.0:
		_mark_t = maxf(_mark_t - delta, 0.0)
	_anim_t += delta
	_tick_anim(delta)


func _physics_process(delta: float) -> void:
	if not alive:
		return
	if stun_t > 0.0:
		velocity = Vector3.ZERO
		return
	if Game.net_mode == "client":
		var h := self as Hero
		if h == null or not h.is_local:
			return
	attack_cd = maxf(attack_cd - delta, 0.0)
	_tick_ai(delta)


func _tick_ai(_delta: float) -> void:
	pass


## Коллизия зависит от body_height/body_radius; переопределяется в Tower.
func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = body_radius
	cap.height = maxf(body_height, body_radius * 2.0)
	shape.shape = cap
	shape.position.y = body_height * 0.5
	add_child(shape)


## Fallback, если визуальной сцены нет.
func _build_visuals() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var mesh := CapsuleMesh.new()
	mesh.radius = body_radius
	mesh.height = maxf(body_height, body_radius * 2.0)
	mi.mesh = mesh
	mi.position.y = body_height * 0.5
	mi.material_override = MatLib.solid(body_color)
	_pose_root.add_child(mi)


## Красит меши сцены цветом команды. Метаданные tint: >1 светлее, <1 темнее.
## Меши, собранные UnitSilhouette, уже используют вершинные цвета — их не трогаем.
func _apply_visual_tint(root: Node) -> void:
	if root == null:
		return
	for child in root.get_children():
		if child is MeshInstance3D and not bool(child.get_meta("keep_mat", false)):
			var tint := float(child.get_meta("tint", 1.0))
			var color := body_color
			if tint > 1.0:
				color = color.lightened(tint - 1.0)
			elif tint < 1.0:
				color = color.darkened(1.0 - tint)
			child.material_override = MatLib.solid(color)
		_apply_visual_tint(child)


## Один общий меш на команду: тёмный блоб-диск + цветное кольцо.
## Это одна поверхность = один draw call вместо двух.
func _add_ground_decal() -> void:
	_ground_decal = Fx.ground_decal_node(team)
	_decal_scale = Vector3(body_radius * 1.55, 1.0, body_radius * 1.55)
	_ground_decal.scale = _decal_scale
	_ground_decal.position.y = 0.006
	add_child(_ground_decal)


func _ring_color() -> Color:
	return Color(0.42, 0.66, 1.0, 0.55) if team == 0 else Color(1.0, 0.38, 0.3, 0.55)


func _start_spawn() -> void:
	_spawn_t = 0.0
	_spawn_dur = SPAWN_TIME
	if _anim_root:
		_anim_root.scale = Vector3.ONE * 0.6


func _emit_spawn_ring() -> void:
	if not alive or not is_inside_tree():
		return
	var parent := get_parent()
	if parent == null:
		return
	Fx.ring(parent, global_position + Vector3(0.0, 0.035, 0.0),
		maxf(body_radius * 1.8 + 0.25, 0.55), _ring_color(), 0.4)


func _refresh_visual_cache() -> void:
	_meshes.clear()
	if visual_root != null:
		_collect_meshes(visual_root)


func _collect_meshes(root: Node) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			_meshes.append(child as MeshInstance3D)
		_collect_meshes(child)


func _find_node(node_name: String) -> Node3D:
	if visual_root == null:
		return null
	return visual_root.find_child(node_name, true, false) as Node3D


func _cache_rig() -> void:
	_body_pivot = _find_node("BodyPivot")
	_torso = _find_node("Torso") as MeshInstance3D
	_head = _find_node("Head") as MeshInstance3D
	_cloak = _find_node("CloakPivot")
	if _cloak == null:
		_cloak = _find_node("Cloak")
	_arm_l = _find_node("ArmL")
	_arm_r = _find_node("ArmR")
	_weapon_l = _find_node("WeaponL")
	_weapon_r = _find_node("WeaponR")
	_leg_l = _find_node("LegL")
	_leg_r = _find_node("LegR")
	_knee_l = _find_node("KneeL")
	_knee_r = _find_node("KneeR")
	_foot_l = _find_node("FootL")
	_foot_r = _find_node("FootR")
	_elbow_l = _find_node("ElbowL")
	_elbow_r = _find_node("ElbowR")

	_base_rot.clear()
	_base_scale.clear()
	_base_pos.clear()
	var nodes: Array = [
		_body_pivot, _torso, _head, _cloak, _arm_l, _arm_r,
		_weapon_l, _weapon_r, _leg_l, _leg_r, _knee_l, _knee_r,
		_foot_l, _foot_r, _elbow_l, _elbow_r,
	]
	for n in nodes:
		if n is Node3D:
			var node := n as Node3D
			_base_rot[node] = node.rotation
			_base_scale[node] = node.scale
			_base_pos[node] = node.position


# ---------------------------------------------------------------- анимация

func _tick_anim(delta: float) -> void:
	_update_spawn(delta)
	_observed_step = global_position - _last_anim_pos
	_observed_step.y = 0.0
	_last_anim_pos = global_position
	if _observed_step.length() > 3.0:
		_observed_step = Vector3.ZERO
	_observed_speed = minf(_observed_step.length() / maxf(delta, 0.001), move_speed * 2.5 + 1.0)
	_update_facing(delta)
	_update_gait(delta)
	_tick_steps(delta)
	_update_attack_state(delta)
	_update_cast_state(delta)
	_tick_slam(delta)
	if _hurt_t > 0.0:
		_hurt_t = maxf(_hurt_t - delta, 0.0)
	_tick_flash(delta)
	_update_body_pose()
	_animate_idle()
	_animate_limbs()
	_update_aura(delta)


func _update_spawn(delta: float) -> void:
	if _spawn_dur <= 0.0:
		return
	_spawn_t += delta
	var k := clampf(_spawn_t / _spawn_dur, 0.0, 1.0)
	var e := 1.0 - pow(1.0 - k, 3.0)
	var s := lerpf(0.6, 1.0, e) + sin(k * PI) * 0.04
	_anim_root.scale = Vector3(s, s, s)
	if k >= 1.0:
		_spawn_dur = 0.0
		_anim_root.scale = Vector3.ONE


func _has_target() -> bool:
	return target != null and is_instance_valid(target) and target.alive


func _update_facing(delta: float) -> void:
	if lock_facing:
		return
	var desired := _face_yaw
	var v := velocity
	v.y = 0.0
	if v.length_squared() > 0.04:
		desired = atan2(v.x, v.z)
	elif _observed_step.length_squared() > 0.0004:
		desired = atan2(_observed_step.x, _observed_step.z)
	elif _has_target():
		var d := target.global_position - global_position
		d.y = 0.0
		if d.length_squared() > 0.0004:
			desired = atan2(d.x, d.z)
	var k := 1.0 - exp(-10.0 * delta)
	_face_yaw = lerp_angle(_face_yaw, desired, k)
	_anim_root.rotation.y = _face_yaw


func _update_gait(delta: float) -> void:
	var speed := maxf(Vector2(velocity.x, velocity.z).length(), _observed_speed)
	var ratio := 0.0
	if move_speed > 0.01 and speed > 0.05:
		ratio = clampf(speed / move_speed, 0.0, 1.0)
	_gait = lerpf(_gait, ratio, 1.0 - exp(-8.0 * delta))
	_walk_phase += delta * (2.0 + 6.5 * minf(speed, move_speed + 1.0))
	if _walk_phase > TAU * 100.0:
		_walk_phase = fmod(_walk_phase, TAU)


## Шаги только у героев и боссов: 40 крипов не должны забивать SFX-пул.
func _tick_steps(delta: float) -> void:
	if not (self is Hero or self is Boss or self is Colossus):
		return
	if _gait < 0.3 or _observed_speed < 0.7:
		_step_t = 0.0
		return
	_step_t -= delta
	if _step_t > 0.0:
		return
	var heavy := self is Boss or self is Colossus
	_step_t = 0.62 if heavy else 0.34
	Sfx.play("step")


func _update_attack_state(delta: float) -> void:
	_attack_k = 0.0
	_attack_lunge = 0.0
	_attack_recoil = 0.0
	if not _attack_active:
		return
	_attack_t += delta
	var f := clampf(_attack_t / maxf(_attack_len, 0.01), 0.0, 1.0)
	if _attack_style == 1:
		var e := sin(f * PI)
		_attack_k = 0.18 * e
		_attack_lunge = -0.06 * e
		_attack_recoil = e
	else:
		if f < 0.3:
			var w := f / 0.3
			_attack_k = smoothstep(0.0, 1.0, w) * 0.85
			_attack_lunge = -0.015 * w
		elif f < 0.55:
			var h := (f - 0.3) / 0.25
			_attack_k = lerpf(0.85, -1.25, smoothstep(0.0, 1.0, h))
			_attack_lunge = 0.1 * smoothstep(0.0, 1.0, h)
		else:
			var r := (f - 0.55) / 0.45
			_attack_k = lerpf(-1.25, 0.0, clampf(r, 0.0, 1.0))
			_attack_lunge = 0.1 * (1.0 - clampf(r, 0.0, 1.0))
		_attack_recoil = sin(f * PI)
	if f >= 1.0:
		_attack_active = false
		_attack_k = 0.0
		_attack_lunge = 0.0
		_attack_recoil = 0.0


## kind: 0 — снаряд, 1 — зона, 2 — лечение/бафф, 3 — рывок.
func play_cast_pose(kind: int, duration := 0.45) -> void:
	_cast_kind = kind
	_cast_len = maxf(duration, 0.12)
	_cast_t = 0.0


func _update_cast_state(delta: float) -> void:
	_cast_k = 0.0
	if _cast_len <= 0.0:
		return
	_cast_t += delta
	var f := clampf(_cast_t / _cast_len, 0.0, 1.0)
	if f < 0.38:
		_cast_k = smoothstep(0.0, 1.0, f / 0.38)
	elif f < 0.58:
		_cast_k = 1.0
	else:
		_cast_k = 1.0 - smoothstep(0.0, 1.0, (f - 0.58) / 0.42)
	if f >= 1.0:
		_cast_len = 0.0
		_cast_k = 0.0


func _update_body_pose() -> void:
	var bob := sin(_anim_t * 2.2) * 0.014 * (1.0 - _gait)
	bob += absf(sin(_walk_phase)) * 0.045 * _gait
	bob *= clampf(body_height / 1.6, 0.65, 1.7)
	_anim_root.position.y = hover_height + bob

	var sx := 1.0
	var sy := 1.0
	if _hurt_t > 0.0:
		var f := 1.0 - _hurt_t / HURT_TIME
		var punch := sin(f * PI)
		sx = 1.0 + punch * 0.1
		sy = 1.0 - punch * 0.12
	_pose_root.scale = Vector3(sx, sy, sx)
	_pose_root.position = Vector3(0.0, 0.0, _attack_lunge + _cast_k * 0.04)
	var recoil_lean := 0.04 if _attack_style == 0 else -0.06
	var cast_lean := 0.14 if _cast_kind == 3 else -0.09
	_pose_root.rotation = Vector3(
		0.1 * _gait - _slam_arm * 0.05 + _attack_recoil * recoil_lean + _cast_k * cast_lean,
		0.0, 0.0
	)


func _animate_idle() -> void:
	var breath := sin(_anim_t * 2.2)
	if _body_pivot != null:
		var bs: Vector3 = _base_scale.get(_body_pivot, Vector3.ONE)
		var amp := 0.016 if body_height < 2.0 else 0.03
		_body_pivot.scale = Vector3(
			bs.x * (1.0 + breath * amp * 0.4),
			bs.y * (1.0 + breath * amp),
			bs.z * (1.0 + breath * amp * 0.4)
		)
		var br: Vector3 = _base_rot.get(_body_pivot, Vector3.ZERO)
		_body_pivot.rotation = Vector3(br.x + breath * 0.008, br.y, br.z + sin(_anim_t * 1.1) * 0.006 + sin(_walk_phase) * 0.035 * _gait)
	elif _torso != null:
		var ts: Vector3 = _base_scale.get(_torso, Vector3.ONE)
		_torso.scale = Vector3(
			ts.x * (1.0 + breath * 0.008),
			ts.y * (1.0 + breath * 0.02),
			ts.z * (1.0 + breath * 0.008)
		)
		var tr: Vector3 = _base_rot.get(_torso, Vector3.ZERO)
		_torso.rotation = Vector3(tr.x + breath * 0.012, tr.y, tr.z)

	if _head != null:
		var hr: Vector3 = _base_rot.get(_head, Vector3.ZERO)
		_head.rotation = Vector3(
			hr.x + breath * 0.04,
			hr.y + sin(_anim_t * 0.7) * 0.06,
			hr.z
		)

	if _cloak != null:
		var cr: Vector3 = _base_rot.get(_cloak, Vector3.ZERO)
		_cloak.rotation = Vector3(
			cr.x + _gait * 0.35 + sin(_anim_t * 1.5 + 0.4) * 0.07,
			cr.y,
			cr.z + sin(_anim_t * 1.1) * 0.02
		)


func _animate_limbs() -> void:
	var swing := sin(_walk_phase) * _gait
	if _leg_l != null:
		var lr: Vector3 = _base_rot.get(_leg_l, Vector3.ZERO)
		_leg_l.rotation = Vector3(lr.x + swing * 0.55, lr.y, lr.z)
	if _leg_r != null:
		var rr: Vector3 = _base_rot.get(_leg_r, Vector3.ZERO)
		_leg_r.rotation = Vector3(rr.x - swing * 0.55, rr.y, rr.z)

	# Колено сгибается только когда нога уходит назад: получается шаг, а не ходули.
	if _knee_l != null:
		var kl: Vector3 = _base_rot.get(_knee_l, Vector3.ZERO)
		_knee_l.rotation = Vector3(kl.x + maxf(0.0, -swing) * 0.70, kl.y, kl.z)
	if _knee_r != null:
		var kr: Vector3 = _base_rot.get(_knee_r, Vector3.ZERO)
		_knee_r.rotation = Vector3(kr.x + maxf(0.0, swing) * 0.70, kr.y, kr.z)

	var cast_l := 0.0
	var cast_r := 0.0
	if _cast_len > 0.0:
		if _cast_kind == 3:
			cast_l = -_cast_k * 0.45
			cast_r = -_cast_k * 0.55
		elif _cast_kind == 0:
			cast_r = _cast_k * 1.15
			cast_l = -_cast_k * 0.25
		else:
			cast_l = -_cast_k * 1.10
			cast_r = -_cast_k * 1.25

	if _elbow_l != null:
		var el: Vector3 = _base_rot.get(_elbow_l, Vector3.ZERO)
		_elbow_l.rotation = Vector3(el.x - maxf(0.0, -swing) * 0.26 - _attack_k * 0.20 - _cast_k * 0.30, el.y, el.z)
	if _elbow_r != null:
		var er: Vector3 = _base_rot.get(_elbow_r, Vector3.ZERO)
		_elbow_r.rotation = Vector3(er.x - maxf(0.0, swing) * 0.26 - _attack_k * 0.34 - _cast_k * 0.25, er.y, er.z)

	if _arm_l != null:
		var al: Vector3 = _base_rot.get(_arm_l, Vector3.ZERO)
		al.x += -swing * 0.35 + cast_l
		if _dual_attack:
			al.x += _attack_k
		_arm_l.rotation = al
	if _arm_r != null:
		var ar: Vector3 = _base_rot.get(_arm_r, Vector3.ZERO)
		ar.x += swing * 0.28 + _attack_k + _slam_arm + cast_r
		_arm_r.rotation = ar

	if _weapon_r != null:
		var wr: Vector3 = _base_rot.get(_weapon_r, Vector3.ZERO)
		wr.x += _attack_k * 0.75 + _cast_k * (1.05 if _cast_kind == 0 else 0.25)
		if _attack_style == 1:
			wr.x += _attack_recoil * 0.1
		_weapon_r.rotation = wr
	if _weapon_l != null:
		var wl: Vector3 = _base_rot.get(_weapon_l, Vector3.ZERO)
		if _dual_attack:
			wl.x += _attack_k * 0.75
		else:
			wl.x += _attack_recoil * 0.08
		_weapon_l.rotation = wl

	if _foot_l != null:
		var fp: Vector3 = _base_pos.get(_foot_l, Vector3.ZERO)
		_foot_l.position = fp + Vector3(0.0, maxf(0.0, sin(_walk_phase)) * 0.13 * _gait, 0.0)
	if _foot_r != null:
		var fpr: Vector3 = _base_pos.get(_foot_r, Vector3.ZERO)
		_foot_r.position = fpr + Vector3(0.0, maxf(0.0, -sin(_walk_phase)) * 0.13 * _gait, 0.0)


func _tick_slam(delta: float) -> void:
	_slam_arm = 0.0
	if _slam_dur <= 0.0:
		return
	_slam_t += delta
	if _slam_t < _slam_dur:
		var f := clampf(_slam_t / _slam_dur, 0.0, 1.0)
		_slam_arm = smoothstep(0.05, 0.8, f) * 2.3
	elif not _slam_struck:
		_slam_struck = true
		_slam_recover = 0.0
		_slam_arm = -1.45
	else:
		_slam_recover += delta
		_slam_arm = lerpf(-1.45, 0.0, clampf(_slam_recover / 0.32, 0.0, 1.0))
		if _slam_recover >= 0.32:
			_slam_dur = 0.0
			_slam_arm = 0.0


## Поднимает правую руку на длительность телеграфа, затем бьёт вниз.
func _play_slam_anim(duration: float) -> void:
	_slam_dur = maxf(duration, 0.15)
	_slam_t = 0.0
	_slam_struck = false
	_slam_recover = 0.0


func _add_aura(color: Color, radius: float) -> void:
	_aura_color = color
	_aura_radius = radius
	_aura = MeshInstance3D.new()
	_aura.name = "Aura"
	_aura.mesh = Fx.torus_mesh(1.0)
	_aura_mat = Fx.ring_material(color)
	_aura.material_override = _aura_mat
	_aura.scale = Vector3(radius, 0.03, radius)
	_aura.position.y = 0.045
	_aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_aura)


func _update_aura(delta: float) -> void:
	if _aura == null:
		return
	var pulse := 0.5 + 0.5 * sin(_anim_t * 1.8)
	if _aura_mat != null:
		var c := _aura_color
		c.a = clampf(_aura_color.a * (0.7 + 0.3 * pulse), 0.0, 1.0)
		_aura_mat.albedo_color = c
	var r := _aura_radius * (1.0 + 0.035 * sin(_anim_t * 1.8))
	_aura.scale = Vector3(r, 0.03, r)
	_aura.rotation.y += delta * 0.25


# ---------------------------------------------------------------- фидбек

func _on_hurt() -> void:
	_hurt_t = HURT_TIME
	if not _flash_on:
		_set_flash(true)
	_flash_t = FLASH_TIME


func _set_flash(on: bool) -> void:
	_flash_on = on
	if _meshes.is_empty():
		return
	var mat: Material = Fx.flash_overlay() if on else null
	for m in _meshes:
		if is_instance_valid(m):
			m.material_overlay = mat


func _tick_flash(delta: float) -> void:
	if _flash_t <= 0.0:
		return
	_flash_t -= delta
	if _flash_t <= 0.0 and _flash_on:
		_set_flash(false)


func _play_attack_anim() -> void:
	_attack_active = true
	_attack_t = 0.0
	_attack_len = clampf(attack_interval * 0.32, 0.2, 0.42)


# ---------------------------------------------------------------- смерть

func _begin_death_visual() -> void:
	_dying = true
	_death_t = 0.0
	_death_burst_done = false
	_attack_active = false
	_attack_k = 0.0
	_flash_t = 0.0
	_set_flash(false)
	if _bar:
		_bar.visible = false
	if _ground_decal:
		_ground_decal.visible = false
	if _aura:
		_aura.visible = false
	if _stun_fx:
		_stun_fx.visible = false

	_death_mat = ShaderMaterial.new()
	_death_ash = Color(0.4, 0.36, 0.33).lerp(body_color, 0.22)
	_death_mat.shader = DISSOLVE_SHADER
	_death_mat.set_shader_parameter("noise_tex", DISSOLVE_NOISE)
	_death_mat.set_shader_parameter("ash_color", _death_ash)
	_death_mat.set_shader_parameter("edge_color", Color(1.0, 0.48, 0.20))
	_death_mat.set_shader_parameter("dissolve", 0.0)

	_death_saved.clear()
	for m in _meshes:
		if not is_instance_valid(m):
			continue
		_death_saved[m] = m.material_override
		m.material_override = _death_mat

	var parent := get_parent()
	if parent != null:
		Fx.ash_burst(parent, global_position + Vector3(0.0, body_height * 0.5, 0.0), _death_ash, 12)


func _tick_death(delta: float) -> void:
	_death_t += delta
	var p := clampf(_death_t / DEATH_TIME, 0.0, 1.0)
	var fall := p * p
	_anim_root.scale = Vector3(1.0 + 0.12 * p, maxf(0.04, 1.0 - 0.9 * p), 1.0 + 0.12 * p)
	_pose_root.position = Vector3(0.0, -0.28 * fall, 0.0)
	_pose_root.rotation = Vector3(0.25 * fall, 0.0, 1.0 * fall)
	if _death_mat != null:
		_death_mat.set_shader_parameter("dissolve", p * 0.92)
	if not _death_burst_done and p > 0.45:
		_death_burst_done = true
		var parent := get_parent()
		if parent != null:
			Fx.ash_burst(parent, global_position + Vector3(0.0, body_height * 0.3, 0.0), _death_ash, 8)


func _reset_visual_state() -> void:
	_dying = false
	_death_t = 0.0
	_death_burst_done = false
	_anim_root.position = Vector3.ZERO
	_anim_root.rotation = Vector3.ZERO
	_anim_root.scale = Vector3.ONE
	_pose_root.transform = Transform3D.IDENTITY
	for m in _death_saved.keys():
		if is_instance_valid(m):
			m.material_override = _death_saved[m]
	_death_saved.clear()
	_death_mat = null
	_hurt_t = 0.0
	_flash_t = 0.0
	if _flash_on:
		_set_flash(false)
	if _bar:
		_bar.visible = not _bar_hidden
	if _ground_decal:
		_ground_decal.visible = true
		_ground_decal.scale = _decal_scale
	if _aura:
		_aura.visible = true
	_face_yaw = 0.0
	_gait = 0.0
	_start_spawn()


func _free_after_death() -> void:
	var tree := get_tree()
	if tree == null:
		return
	await tree.create_timer(DEATH_TIME + 0.06).timeout
	if is_inside_tree():
		if Net.is_host and multiplayer.multiplayer_peer != null:
			# Деспавн после анимации: клиент успевает показать растворение.
			Net.broadcast_despawn(net_id)
		queue_free()


# ---------------------------------------------------------------- бой

## Оглушение/остановка времени: юнит не двигается и не кастует.
func stun(duration: float) -> void:
	if not alive or duration <= 0.0:
		return
	stun_t = maxf(stun_t, duration)
	velocity = Vector3.ZERO
	_gait = 0.0
	if _stun_fx == null:
		_stun_fx = Fx.ring_node(0.55, Color(0.68, 0.88, 1.0, 0.65))
		_stun_fx.name = "StunRing"
		_stun_fx.position.y = 0.05
		add_child(_stun_fx)
	_stun_fx.visible = true


func is_stunned() -> bool:
	return stun_t > 0.0


## Метка: помеченный враг получает больше урона именно от источника метки.
func mark_by(source: Unit, duration: float, bonus: float) -> void:
	if source == null or duration <= 0.0:
		return
	_mark_source = source
	_mark_t = maxf(_mark_t, duration)
	_mark_bonus = maxf(_mark_bonus, bonus)


func take_damage(amount: float, source: Node = null) -> void:
	if Game.net_mode == "client":
		return
	if not alive or invulnerable:
		return
	var damage := amount
	var crit := false
	if _mark_t > 0.0 and source == _mark_source:
		damage *= 1.0 + _mark_bonus
	damage *= damage_taken_mult
	if source is Hero:
		if Game.rng.randf() < 0.12:
			damage *= 1.5
			crit = true
	# Цифры показываем и по врагам, и по игроку (входящий урон — красным).
	if source is Hero:
		Juice.damage_number(global_position + Vector3(0.0, 1.5, 0.0), damage, crit)
		Juice.hitstop()
	elif self is Hero:
		Juice.damage_number(global_position + Vector3(0.0, 1.7, 0.0), damage, false, "player")
	hp = maxf(hp - damage, 0.0)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
	EventBus.unit_damaged.emit(self, damage, source)
	if hp <= 0.0:
		_die(source)
		return
	_on_hurt()


func set_hp(value: float) -> void:
	var prev := hp
	hp = clampf(value, 0.0, max_hp)
	if _bar:
		_bar.set_ratio(hp / maxf(max_hp, 1.0))
	if alive and hp < prev - 0.01:
		_on_hurt()


## Состояние жизни из снапшота (клиент): включает растворение и сброс после респавна.
func apply_remote_alive(value: bool) -> void:
	if alive == value:
		if value:
			visible = true
		return
	alive = value
	if value:
		visible = true
		collision_layer = 1
		_reset_visual_state()
	else:
		collision_layer = 0
		_begin_death_visual()


## HUD/овертипы скрывают 3D-бар, не отключая его обновление.
func set_3d_bar_hidden(value: bool) -> void:
	_bar_hidden = value
	if _bar != null:
		_bar.visible = not value and not _dying


func _exit_tree() -> void:
	Net.unregister_unit(self)


func _die(killer: Node) -> void:
	if not alive:
		return
	alive = false
	collision_layer = 0
	EventBus.unit_died.emit(self, killer)
	died.emit(self)
	Sfx.play("death")
	if Game.net_mode != "client" and (self is Boss or self is Oracle or self is Colossus or (self is Minion and (self as Minion).tier >= 4.0)):
		if not (self is Minion) or Game.rng.randf() < 0.5:
			var gear := ItemPickup.new()
			var luck := 18.0 if self is Boss else 10.0
			var inst := Catalog.random_gear_instance(luck)
			gear.instance = inst
			get_parent().add_child(gear)
			gear.global_position = global_position + Vector3(0.0, 0.3, 0.0)
			if Game.net_mode == "host":
				Net.broadcast_gear_drop(gear.global_position, inst)
		if self is Boss:
			var heal_drop := Pickup.new()
			heal_drop.heal = 250.0
			get_parent().add_child(heal_drop)
			heal_drop.global_position = global_position + Vector3(1.2, 0.3, 0.0)
	_begin_death_visual()
	_free_after_death()


func can_attack() -> bool:
	return alive and attack_cd <= 0.0 and target != null and is_instance_valid(target) and target.alive


func do_attack() -> void:
	if not can_attack():
		return
	if global_position.distance_to(target.global_position) > attack_range:
		return
	attack_cd = attack_interval
	_play_attack_anim()
	_perform_attack(target)


func _perform_attack(victim: Unit) -> void:
	victim.take_damage(attack_damage, self)


func _move_toward(point: Vector3) -> void:
	var dir := point - global_position
	dir.y = 0.0
	if dir.length() < 0.12:
		velocity = Vector3.ZERO
		return
	velocity = dir.normalized() * move_speed
	move_and_slide()
