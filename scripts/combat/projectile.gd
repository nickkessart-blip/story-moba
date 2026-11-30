class_name Projectile
extends Area3D
## Снаряд: летит по direction либо самонаводится на homing.
## Визуал — каменная сфера в cel-стиле (paint-текстура, полосы, rim)
## плюс emissive-ореол цвета команды/героя: 2 поверхности = 2 draw call.

var team := 0
var damage := 10.0
var speed := 18.0
var radius := 0.25
var life := 2.0
var direction := Vector3.FORWARD
var owner_unit: Node3D = null
var homing: Unit = null
## Цвет команды/героя — для попадания, чтобы VFX совпадал со снарядом.
var fx_color := Color.WHITE

var _orb: MeshInstance3D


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

	fx_color = _pick_color()

	_orb = MeshInstance3D.new()
	_orb.name = "Orb"
	_orb.mesh = Fx.orb_mesh(radius)
	_orb.material_override = Fx.orb_material(fx_color)
	add_child(_orb)

	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = Fx.orb_halo_mesh(radius)
	halo.material_override = Fx.orb_halo_material(fx_color)
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)

	body_entered.connect(_on_body_entered)


func _pick_color() -> Color:
	var color := Color(0.55, 0.8, 1.0) if team == 0 else Color(1.0, 0.55, 0.3)
	if owner_unit is Hero and (owner_unit as Hero).body_color != Color.WHITE:
		color = (owner_unit as Hero).body_color.lightened(0.35)
	return color


func _physics_process(delta: float) -> void:
	if homing != null and is_instance_valid(homing) and homing.alive:
		direction = (homing.global_position + Vector3(0.0, 0.5, 0.0) - global_position).normalized()
	global_position += direction * speed * delta
	if _orb != null:
		# Медленное вращение проявляет handpainted-камень, cel-полосы «играют».
		_orb.rotate_y(delta * 0.7)
	life -= delta
	if life <= 0.0:
		queue_free()


func _on_body_entered(body: Node3D) -> void:
	if not (body is Unit):
		return
	var u := body as Unit
	if u == owner_unit or u.team == team or not u.alive:
		return
	# Владелец мог умереть/быть освобождён, пока снаряд летел.
	var src: Node = owner_unit if is_instance_valid(owner_unit) else null
	u.take_damage(damage, src)
	Sfx.play("hit")
	Fx.hit_flash(get_parent(), global_position, fx_color.lerp(Fx.HIT_WARM, 0.3))
	queue_free()
