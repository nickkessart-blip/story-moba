extends Node
## Офлайн-рендер иконок предметов из 3D-моделей в assets/ui/items.

const MODELS := {
	"blade": "res://assets_src/thirdparty/kaykit/weapons/sword_B.gltf",
	"hammer": "res://assets_src/thirdparty/kaykit/weapons/hammer_A.gltf",
	"plate": "res://assets_src/thirdparty/loot/Shield_Wooden.gltf",
	"cloak": "res://assets_src/thirdparty/loot/Scroll_2.gltf",
	"hourglass": "res://assets_src/thirdparty/loot/Key_Gold.gltf",
	"ember": "res://assets_src/thirdparty/loot/Potion_4.gltf",
	"potion_hp": "res://assets_src/thirdparty/loot/Potion_1.gltf",
	"potion_mana": "res://assets_src/thirdparty/loot/Potion_2.gltf",
	"scroll_fire": "res://assets_src/thirdparty/loot/Scroll_1.gltf",
	"relic_dust": "res://assets_src/thirdparty/loot/Coin_Pile.gltf",
}


func _ready() -> void:
	var out_dir := "res://assets/ui/items"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	for id in MODELS.keys():
		await _render(String(id), String(MODELS[id]), out_dir)
	print("ITEM_ICONS done")
	get_tree().quit()


func _render(id: String, path: String, out_dir: String) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		print("MISSING ", path)
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)

	var root := Node3D.new()
	vp.add_child(root)
	var model := ps.instantiate() as Node3D
	root.add_child(model)
	await get_tree().process_frame
	var box := _aabb(model, Transform3D.IDENTITY)
	var center := box.position + box.size * 0.5
	var max_dim := maxf(maxf(box.size.x, box.size.y), maxf(box.size.z, 0.001))
	var scale := 1.55 / maxf(max_dim, 0.001)
	model.scale = Vector3.ONE * scale
	model.position = -center * scale

	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.9
	root.add_child(cam)
	cam.look_at_from_position(Vector3(0.65, 0.55, 2.4), Vector3(0, 0.05, 0), Vector3.UP)
	cam.current = true

	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-42, -38, 0)
	light.light_energy = 1.7
	root.add_child(light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 135, 0)
	fill.light_energy = 0.8
	root.add_child(fill)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0, 0, 0, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.55, 0.58, 0.65)
	e.ambient_light_energy = 1.2
	env.environment = e
	root.add_child(env)

	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	img.save_png(ProjectSettings.globalize_path(out_dir + "/" + id + ".png"))
	print("ICON ", id)
	vp.queue_free()
	await get_tree().process_frame


func _aabb(node: Node, xf: Transform3D) -> AABB:
	var result := AABB()
	var first := true
	var stack: Array = [[node, xf]]
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var n: Node = pair[0]
		var t: Transform3D = pair[1]
		if n is Node3D:
			t = t * (n as Node3D).transform
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
			var b: AABB = t * (n as MeshInstance3D).mesh.get_aabb()
			result = b if first else result.merge(b)
			first = false
		for c in n.get_children():
			stack.append([c, t])
	return result
