class_name Tower
extends Unit
## Стационарная башня: сама выбирает цель и стреляет самонаводящимся снарядом.
## Башни не бьют башни — иначе матч заканчивался бы сам за 30 секунд.

var _retarget := 0.0
var _crystal: MeshInstance3D
var _crystal_pivot: Node3D
var _orbit: Node3D
var _pulse := 0.0
var _crystal_base_y := 3.1

const VISUAL := preload("res://scenes/units/tower_body.tscn")
const Silhouette := preload("res://scripts/units/unit_silhouette.gd")
const TOWER_ASSET := "res://assets_src/thirdparty/environment/rts/WatchTower_FirstAge_Level1.gltf"


func _ready() -> void:
	max_hp = 1900.0
	move_speed = 0.0
	attack_range = 9.5
	attack_damage = 75.0
	attack_interval = 1.35
	body_height = 3.4
	body_radius = 0.9
	xp_reward = 250.0
	visual_scene = VISUAL
	lock_facing = true
	super._ready()

	Silhouette.build_tower(visual_root, body_color)
	_build_asset_tower()
	_apply_visual_tint(visual_root)
	_refresh_visual_cache()
	_cache_rig()
	if _crystal == null:
		_crystal = visual_root.find_child("Crystal", true, false) as MeshInstance3D
	if _crystal_pivot == null:
		_crystal_pivot = visual_root.find_child("CrystalPivot", true, false) as Node3D
	if _orbit == null:
		_orbit = visual_root.find_child("Orbit", true, false) as Node3D

	var ring_color := Color(0.35, 0.55, 1.0, 0.12) if team == 0 else Color(1.0, 0.4, 0.3, 0.14)
	var range_ring := Fx.ring_node(attack_range, ring_color)
	range_ring.position.y = 0.03
	add_child(range_ring)


func _build_asset_tower() -> void:
	if OS.get_environment("TOWER_ASSET_OFF") == "1":
		return
	if not ResourceLoader.exists(TOWER_ASSET):
		return
	var ps := load(TOWER_ASSET) as PackedScene
	if ps == null:
		return
	var node := ps.instantiate() as Node3D
	if node == null:
		return
	var box := _mesh_aabb(node)
	if box.size.y < 0.1:
		node.queue_free()
		return
	var k := 3.55 / box.size.y
	node.scale = Vector3.ONE * k
	node.position.y = -box.position.y * k
	# Прячем процедурную башню, оставляем только ассет.
	for mi in visual_root.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).visible = false
	_pose_root.add_child(node)
	var mat := Cel.material("flat", Color(0.78, 0.82, 0.90), 0.0, 0.3, true, 3.0, 0.22, false)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		m.material_override = mat
		m.set_meta("keep_mat", true)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	# Свой кристалл/орбита поверх ассета.
	_crystal_base_y = 3.52
	_crystal_pivot = Node3D.new()
	_crystal_pivot.name = "CrystalPivot"
	_crystal_pivot.position.y = _crystal_base_y
	_pose_root.add_child(_crystal_pivot)
	_crystal = MeshInstance3D.new()
	_crystal.name = "Crystal"
	var cm := SphereMesh.new()
	cm.radius = 0.42
	cm.height = 0.86
	_crystal.mesh = cm
	_crystal.material_override = MatLib.solid(body_color.lightened(0.45))
	_crystal.set_meta("keep_mat", true)
	_crystal_pivot.add_child(_crystal)
	_orbit = Node3D.new()
	_orbit.name = "Orbit"
	_orbit.position.y = _crystal_base_y
	_pose_root.add_child(_orbit)
	var ring := MeshInstance3D.new()
	ring.mesh = Fx.torus_mesh(0.82)
	ring.material_override = Fx.ring_material(Color(body_color.r, body_color.g, body_color.b, 0.55))
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_orbit.add_child(ring)


func _mesh_aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and n.mesh != null:
			var b: AABB = (n as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
		for c in n.get_children():
			stack.append(c)
	return box


func _tick_anim(delta: float) -> void:
	super._tick_anim(delta)
	_pulse = maxf(_pulse - delta * 3.5, 0.0)
	if _crystal != null:
		var s := 1.0 + sin(_anim_t * 2.1) * 0.055 + _pulse * 0.28
		_crystal.scale = Vector3(s, s, s)
	if _crystal_pivot != null:
		_crystal_pivot.position.y = _crystal_base_y + sin(_anim_t * 1.7) * 0.07
	if _orbit != null:
		_orbit.rotation.y += delta * 0.55


func _build_collision() -> void:
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = body_radius
	cyl.height = body_height
	shape.shape = cyl
	shape.position.y = body_height * 0.5
	add_child(shape)


func _build_visuals() -> void:
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 1.1
	bm.bottom_radius = 1.3
	bm.height = 0.6
	base.mesh = bm
	base.position.y = 0.3
	base.material_override = MatLib.solid(Color(0.25, 0.27, 0.3))
	_pose_root.add_child(base)

	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.55
	sm.bottom_radius = 0.9
	sm.height = 2.2
	shaft.mesh = sm
	shaft.position.y = 1.7
	shaft.material_override = MatLib.solid(body_color)
	_pose_root.add_child(shaft)

	var crystal := MeshInstance3D.new()
	crystal.name = "Crystal"
	var cm := SphereMesh.new()
	cm.radius = 0.45
	cm.height = 0.9
	crystal.mesh = cm
	crystal.position.y = 3.1
	crystal.material_override = MatLib.solid(body_color.lightened(0.45))
	_pose_root.add_child(crystal)


## Правило AshVeil: без союзной волны герой бьёт строение на 45%.
func take_damage(amount: float, source: Node = null) -> void:
	if not alive or invulnerable:
		return
	var final_damage := amount
	if source is Hero and not _has_allied_wave_near():
		final_damage *= 0.45
	super.take_damage(final_damage, source)


func _has_allied_wave_near() -> bool:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Minion:
			var m := n as Minion
			if m.alive and m.team != team and m.global_position.distance_to(global_position) <= 12.0:
				return true
	return false


func _tick_ai(delta: float) -> void:
	_retarget -= delta
	if _retarget <= 0.0:
		_retarget = 0.3
		target = _pick_target()

	if target == null or not is_instance_valid(target) or not target.alive:
		return
	if can_attack():
		_shoot(target)


func _pick_target() -> Unit:
	var best: Unit = null
	var best_d := attack_range
	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u := n as Unit
		if u == self or not u.alive or u.team == team or u is Tower:
			continue
		var d := global_position.distance_to(u.global_position)
		if d <= best_d:
			best_d = d
			best = u
	return best


func _shoot(victim: Unit) -> void:
	_pulse = 1.0
	var p := Projectile.new()
	p.team = team
	p.damage = attack_damage
	p.speed = 24.0
	p.radius = 0.3
	p.homing = victim
	p.owner_unit = self
	get_parent().add_child(p)
	var muzzle := global_position + Vector3(0.0, body_height * 0.9, 0.0)
	p.global_position = muzzle
	p.direction = (victim.global_position + Vector3(0.0, 0.5, 0.0) - muzzle).normalized()
	attack_cd = attack_interval
