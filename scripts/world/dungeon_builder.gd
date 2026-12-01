class_name DungeonBuilder
extends RefCounted
## «Затонувшие катакомбы»: каменный пол/стены/колонны/факелы из KayKit Dungeon.
## Вся статика сливается в 3 ArrayMesh (пол, стены, факелы) — 3 draw call.
## Старая арена не меняется: ветка вызывается только для mission_id == "catacombs".

const DIR := "res://assets_src/thirdparty/dungeon/"
const FLOOR_L := DIR + "floor_tile_large.gltf"
const FLOOR_S := DIR + "floor_tile_small.gltf"
const WALL := DIR + "wall.gltf"
const ARCH := DIR + "wall_arched.gltf"
const PILLAR := DIR + "pillar.gltf"
const TORCH := DIR + "torch_mounted.gltf"
const STAIRS := DIR + "stairs.gltf"

const FOG := Color(0.045, 0.065, 0.075)

static var _material_cache: ShaderMaterial = null


static func build(parent: Node3D) -> Node3D:
	if parent == null or parent.has_node("Dungeon"):
		return null
	var root := Node3D.new()
	root.name = "Dungeon"
	parent.add_child(root)

	# Старые серые укрытия арены внутри подземного пола не нужны.
	for i in range(1, 5):
		var cover := parent.get_node_or_null("Arena/Cover%d" % i)
		if cover != null:
			cover.queue_free()

	var floor_parts: Array = []
	for x in [-18.0, -14.0, -10.0, -6.0, -2.0, 2.0, 6.0, 10.0, 14.0, 18.0]:
		for z in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
			_add(floor_parts, FLOOR_L, Vector3(x, 0.005, z))
	# Подиум под сундук: маленькие плитки поверх большого пола.
	for x in [3.6, 5.6]:
		for z in [1.7, 3.7]:
			_add(floor_parts, FLOOR_S, Vector3(x, 0.014, z))
	var floor_mesh := _merge(floor_parts)
	_mesh_node(root, "DungeonFloor", floor_mesh)

	var wall_parts: Array = []
	for x in [-16.0, -12.0, -8.0, -4.0, 4.0, 8.0, 12.0, 16.0]:
		_add(wall_parts, WALL, Vector3(x, 0.0, -5.8))
	_add(wall_parts, ARCH, Vector3(0.0, 0.0, -5.8))
	_add(wall_parts, STAIRS, Vector3(0.0, 0.0, -9.6), 0.0, 0.8)
	# Боковые стены по краям арены: закрывают «пустоту» за полом.
	for side in [-19.0, 19.0]:
		for z in [-10.0, -6.0, -2.0, 2.0, 6.0, 10.0]:
			_add(wall_parts, WALL, Vector3(side, 0.0, z), PI * 0.5)
	for spot in [
		Vector3(-7.2, 0.0, -4.6), Vector3(7.2, 0.0, -4.6),
		Vector3(-7.2, 0.0, 4.6), Vector3(7.2, 0.0, 4.6),
	]:
		_add(wall_parts, PILLAR, spot, 0.0, 0.64)
	var wall_mesh := _merge(wall_parts)
	_mesh_node(root, "DungeonWalls", wall_mesh)

	var torch_parts: Array = []
	var flame_spots: Array = []
	var torch_spots := [
		Vector3(-6.0, 2.15, -5.25), Vector3(0.0, 2.15, -5.25), Vector3(6.0, 2.15, -5.25),
		Vector3(-7.2, 2.0, 5.05), Vector3(7.2, 2.0, 5.05),
	]
	for spot in torch_spots:
		_add(torch_parts, TORCH, spot)
		flame_spots.append(spot + Vector3(0.0, 0.57, 0.36))
	var torch_mesh := _merge(torch_parts)
	_mesh_node(root, "DungeonTorches", torch_mesh)
	_flames(root, flame_spots)

	_light_torches(root, [torch_spots[3], torch_spots[4]])
	_puddles(root)
	_chest(root)
	_npc(root)
	return root


static func _add(parts: Array, path: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
	parts.append([path, Transform3D(basis, pos)])


## Все меши пака используют один атлас: можно слить в один ArrayMesh с UV.
static func _merge(parts: Array) -> ArrayMesh:
	if parts.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for item in parts:
		var path := String(item[0])
		var xf: Transform3D = item[1]
		var ps := load(path) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate()
		if inst is Node3D:
			any = _append(st, inst, xf) or any
		inst.free()
	if not any:
		return null
	return st.commit() as ArrayMesh


static func _append(st: SurfaceTool, node: Node, xf: Transform3D) -> bool:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	var any := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				st.append_from(mi.mesh, s, t)
				any = true
	for c in node.get_children():
		any = _append(st, c, t) or any
	return any


static func _mesh_node(root: Node3D, node_name: String, mesh: ArrayMesh) -> MeshInstance3D:
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _material() -> ShaderMaterial:
	if _material_cache != null:
		return _material_cache
	var tex := load(DIR + "dungeon_texture.png") as Texture2D
	_material_cache = Cel.textured(tex, Color(0.66, 0.73, 0.77), 1.0, false, 0.0, false)
	_material_cache.set_shader_parameter("fog_density", 0.032 if Settings.fog else 0.0)
	_material_cache.set_shader_parameter("fog_color", FOG)
	return _material_cache


static func _flames(root: Node3D, spots: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = EnvKit.sphere(0.14, 0.34, 7, 4)
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(), spots[i]))
	var node := MultiMeshInstance3D.new()
	node.name = "TorchFlames"
	node.multimesh = mm
	node.material_override = EnvKit.emissive(Color(1.0, 0.56, 0.20), 1.9, 0.95)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)


static func _light_torches(root: Node3D, spots: Array) -> void:
	for i in spots.size():
		var base: Vector3 = spots[i]
		var flicker := PropFlicker.new()
		flicker.name = "TorchLight%d" % i
		root.add_child(flicker)
		flicker.position = base + Vector3(0.0, 0.62, 0.55)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.58, 0.24)
		light.light_energy = 1.25
		light.omni_range = 7.0
		light.omni_attenuation = 1.3
		light.shadow_enabled = false
		flicker.add_child(light)
		flicker.light = light
		flicker.base_energy = 1.25


static func _puddles(root: Node3D) -> void:
	_puddle(root, Vector3(-4.4, 0.06, 3.7), 1.55)
	_puddle(root, Vector3(4.9, 0.06, -3.6), 1.10)


## Затопленные пятна: тонкий матовый диск, без отражений и «чёрной дыры».
static func _puddle(root: Node3D, pos: Vector3, radius: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.92
	mesh.height = 0.012
	mesh.radial_segments = 28
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = "Puddle"
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.10, 0.29, 0.31, 0.38)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _chest(root: Node3D) -> void:
	var chest := LootChest.new()
	chest.name = "BossLootChest"
	root.add_child(chest)
	chest.position = Vector3(4.6, 0.075, 2.7)
	chest.rotation.y = PI * 0.75


static func _npc(root: Node3D) -> void:
	var npc := DungeonNpc.new()
	npc.name = "CaptiveSpirit"
	root.add_child(npc)
	npc.position = Vector3(-10.2, 0.02, 3.4)
