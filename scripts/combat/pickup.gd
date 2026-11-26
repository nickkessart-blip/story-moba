class_name Pickup
extends Area3D
## Лечебная сфера с элиты/босса. Подбирается союзным героем.

var heal := 150.0
var _t := 0.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.6
	shape.shape = sphere
	add_child(shape)

	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.28
	mesh.height = 0.56
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 1.0, 0.6)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = Color(0.3, 0.9, 0.45)
	mat.emission_energy_multiplier = 1.2
	mi.material_override = mat
	mi.position.y = 0.6
	add_child(mi)

	body_entered.connect(_on_body_entered)
	_t = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	rotate_y(delta * 2.0)
	position.y = 0.05 + sin(_t * 3.0) * 0.08


func _on_body_entered(body: Node3D) -> void:
	if body is Hero:
		var hero := body as Hero
		if hero.alive and hero.team == 0:
			hero.set_hp(minf(hero.hp + heal, hero.max_hp))
			Sfx.play("heal")
			queue_free()
