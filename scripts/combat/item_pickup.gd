class_name ItemPickup
extends Area3D
## Дроп снаряжения с элиты/босса. Подбирается союзным героем и экипируется.

var item: ItemDef


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	monitoring = true

	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.8
	shape.shape = sphere
	add_child(shape)

	var color := Color(1.0, 0.8, 0.4)
	if item != null:
		match item.slot:
			ItemDef.Slot.WEAPON:
				color = Color(1.0, 0.45, 0.35)
			ItemDef.Slot.ARMOR:
				color = Color(0.45, 0.7, 1.0)
			ItemDef.Slot.TRINKET:
				color = Color(0.75, 0.5, 1.0)

	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.5, 0.5, 0.5)
	mi.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.1
	mi.material_override = mat
	add_child(mi)
	mi.position.y = 0.6

	if item != null:
		var label := Label3D.new()
		label.text = item.title
		label.font_size = 36
		label.outline_size = 10
		label.modulate = color
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.005
		add_child(label)
		label.position.y = 1.3

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	rotate_y(delta * 1.6)


func _on_body_entered(body: Node3D) -> void:
	if not (body is Hero):
		return
	var hero := body as Hero
	if not hero.alive or hero.team != 0 or item == null:
		return
	hero.apply_item(item)
	EventBus.item_equipped.emit(item)
	Sfx.play("level")
	queue_free()
