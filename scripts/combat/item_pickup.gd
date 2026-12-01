class_name ItemPickup
extends Area3D
## Дроп предмета: небольшой кованый сундук с рунным свечением.
## Cel-материалы, без PBR; предмет читается на тёмной арене.

var item: ItemDef
var instance: Dictionary = {}


func _ready() -> void:
	if instance.is_empty() and item != null:
		instance = {"id": item.id, "qty": 1, "rarity": int(item.rarity), "affixes": []}
	if not instance.is_empty():
		var def := Catalog.item_by_id(String(instance.get("id", "")))
		if def != null:
			item = def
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

	var chest := Node3D.new()
	chest.name = "Chest"
	add_child(chest)
	chest.position.y = 0.35

	var wood := Cel.material("wood", Color(0.78, 0.48, 0.30), 0.85, 0.9, true, 3.0, 0.10)
	var metal := Cel.material("metal", Color(0.62, 0.66, 0.68), 0.90, 0.7, true, 3.0, 0.12)
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.52, 0.30, 0.36)
	body.mesh = bm
	body.material_override = wood
	body.position.y = 0.16
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(body)

	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.54, 0.12, 0.38)
	lid.mesh = lm
	lid.material_override = wood
	lid.position.y = 0.36
	lid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(lid)

	for z in [-0.13, 0.13]:
		var band := MeshInstance3D.new()
		var bdm := BoxMesh.new()
		bdm.size = Vector3(0.56, 0.34, 0.046)
		band.mesh = bdm
		band.material_override = metal
		band.position = Vector3(0.0, 0.17, z)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		chest.add_child(band)

	var rune := MeshInstance3D.new()
	var rm := BoxMesh.new()
	rm.size = Vector3(0.14, 0.14, 0.02)
	rune.mesh = rm
	rune.material_override = Cel.magic(color, Color(1.0, 0.95, 0.8), 0.0)
	rune.position = Vector3(0.0, 0.23, 0.19)
	rune.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chest.add_child(rune)

	if item != null:
		var label := Label3D.new()
		label.text = Inventory.display_title(instance)
		label.font_size = 36
		label.outline_size = 10
		label.modulate = color
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.pixel_size = 0.005
		add_child(label)
		label.position.y = 1.3

	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	rotate_y(delta * 0.9)


func _on_body_entered(body: Node3D) -> void:
	if not (body is Hero):
		return
	var hero := body as Hero
	if not hero.alive or hero.team != 0 or item == null or not hero.is_local:
		return
	if not Inventory.add_instance(instance):
		var hud := get_tree().get_first_node_in_group("hud")
		if hud != null and hud.has_method("toast"):
			hud.toast("Сумка полна — предмет остался на земле", 3.0)
		return
	var hud2 := get_tree().get_first_node_in_group("hud")
	if hud2 != null and hud2.has_method("toast"):
		hud2.toast("В сумку: %s" % Inventory.display_title(instance), 3.0)
	Sfx.play("level")
	queue_free()
