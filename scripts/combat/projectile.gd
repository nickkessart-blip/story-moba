class_name Projectile
extends Area3D
## Снаряд: летит по direction либо самонаводится на homing.

var team := 0
var damage := 10.0
var speed := 18.0
var radius := 0.25
var life := 2.0
var direction := Vector3.FORWARD
var owner_unit: Node3D = null
var homing: Unit = null


func _ready() -> void:
	add_to_group("projectiles")
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	add_child(shape)

	var color := Color(0.55, 0.8, 1.0) if team == 0 else Color(1.0, 0.55, 0.3)
	if owner_unit is Hero and (owner_unit as Hero).body_color != Color.WHITE:
		color = (owner_unit as Hero).body_color.lightened(0.35)
	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.4
	mi.material_override = mat
	add_child(mi)

	var halo := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = radius * 1.9
	hm.height = radius * 3.8
	halo.mesh = hm
	var halo_mat := StandardMaterial3D.new()
	halo_mat.albedo_color = Color(color.r, color.g, color.b, 0.22)
	halo_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	halo_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	halo.material_override = halo_mat
	add_child(halo)

	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if homing != null and is_instance_valid(homing) and homing.alive:
		direction = (homing.global_position + Vector3(0.0, 0.5, 0.0) - global_position).normalized()
	global_position += direction * speed * delta
	life -= delta
	if life <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if not (body is Unit):
		return
	var u := body as Unit
	if u == owner_unit or u.team == team or not u.alive:
		return
	u.take_damage(damage, owner_unit)
	Sfx.play("hit")
	Fx.hit_flash(get_parent(), global_position, Color(1.0, 0.85, 0.4))
	queue_free()
