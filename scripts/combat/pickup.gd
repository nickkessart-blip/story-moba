class_name Pickup
extends Area3D
## Лечебная сфера: зелёный кристалл с cel-материалом и магическим ореолом.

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
	mesh.radial_segments = 10
	mesh.rings = 6
	mi.mesh = mesh
	mi.material_override = Cel.material("jade", Color(0.45, 1.0, 0.62), 0.9, 0.9, true, 3.0, 0.35)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.6
	add_child(mi)

	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.38
	hm.height = 0.76
	hm.radial_segments = 10
	hm.rings = 6
	halo.mesh = hm
	halo.material_override = Cel.magic(Color(0.35, 0.9, 0.55), Color(0.8, 1.0, 0.75), 0.0)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.position.y = 0.6
	add_child(halo)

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
