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

	var mi := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mi.mesh = mesh
	mi.material_override = MatLib.solid(Color(1.0, 0.85, 0.35))
	add_child(mi)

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
	Fx.flash(get_parent(), global_position, Color(1.0, 0.85, 0.4))
	queue_free()
