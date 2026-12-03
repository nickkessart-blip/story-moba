class_name AtlasTurret
extends Node3D
## Ремонтно-боевая турель Атласа после трансформации: живёт несколько секунд,
## сама выбирает ближайшего врага и бьёт импульсом.

var team := 0
var lifetime := 8.0
var shot_damage := 20.0
var radius := 6.0
var interval := 0.9
var heal_owner: Node = null

var _t := 0.0
var _cd := 0.0
var _pulse := 0.0
var _heal_acc := 0.0


func _ready() -> void:
	add_to_group("atlas_turret")
	_build_visual()
	_cd = 0.25


func _build_visual() -> void:
	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.42
	bm.bottom_radius = 0.58
	bm.height = 0.32
	bm.radial_segments = 8
	base.mesh = bm
	base.material_override = _mat(Color(0.22, 0.26, 0.30))
	base.position.y = 0.16
	add_child(base)

	var column := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22
	cm.bottom_radius = 0.30
	cm.height = 1.0
	cm.radial_segments = 8
	column.mesh = cm
	column.material_override = _mat(Color(0.30, 0.34, 0.38))
	column.position.y = 0.78
	add_child(column)

	var core := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.22
	sm.height = 0.44
	core.mesh = sm
	var core_mat := _mat(Color(1.0, 0.62, 0.24))
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.55, 0.20)
	core_mat.emission_energy_multiplier = 1.4
	core.material_override = core_mat
	core.position.y = 1.38
	core.name = "Core"
	add_child(core)

	var ring := Fx.ring_node(radius, Color(1.0, 0.62, 0.24, 0.20))
	ring.position.y = 0.03
	add_child(ring)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.24)
	light.light_energy = 0.75
	light.omni_range = 4.5
	light.shadow_enabled = false
	light.position.y = 1.4
	add_child(light)
	_pulse = 0.0


func _mat(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.9
	return mat


func _process(delta: float) -> void:
	_t += delta
	_pulse += delta
	var core := get_node_or_null("Core") as Node3D
	if core != null:
		core.rotation.y += delta * 2.2
		core.position.y = 1.38 + sin(_pulse * 3.0) * 0.04
	if _t >= lifetime:
		queue_free()
		return
	if heal_owner != null and is_instance_valid(heal_owner) and heal_owner.alive:
		_heal_acc += delta
		if _heal_acc >= 1.0:
			_heal_acc = 0.0
			heal_owner.set_hp(minf(heal_owner.hp + heal_owner.max_hp * 0.04, heal_owner.max_hp))
	_cd -= delta
	if _cd > 0.0:
		return
	_cd = interval
	var target := _nearest_enemy()
	if target == null:
		return
	target.take_damage(shot_damage, self)
	Fx.flash(get_parent(), target.global_position + Vector3(0.0, 0.8, 0.0), Color(1.0, 0.62, 0.24))
	Fx.ring(get_parent(), target.global_position, 0.8, Color(1.0, 0.62, 0.24, 0.5), 0.2)


func _nearest_enemy() -> Unit:
	var best: Unit = null
	var best_d := radius
	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u := n as Unit
		if not u.alive or u.team == team:
			continue
		var d := global_position.distance_to(u.global_position)
		if d <= best_d:
			best_d = d
			best = u
	return best
