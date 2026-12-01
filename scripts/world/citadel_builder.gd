class_name CitadelBuilder
extends RefCounted
## «Павшая цитадель»: финальная крепость нежити из ещё не использованных
## моделей Ultimate Fantasy RTS (Temple/TownCenter/WallTowers/WatchTower/Wonder).
## Зубчатые стены, ворота с башнями, разрушенные дома, камни, сосны и жаровни.
## Статика слита в 4 ArrayMesh по материалам; коллизии зданий и стен — отдельным
## StaticBody3D. Ветка вызывается только для mission_id == "citadel", границы
## арены (arena.tscn) не трогаем.

const DIR := "res://assets_src/thirdparty/citadel/"
const GRAVE := "res://assets_src/thirdparty/village/graveyard/"
const NAT := "res://assets_src/thirdparty/environment/nature/"

const FOG := Color(0.150, 0.165, 0.285)

static var _mats: Dictionary = {}


static func build(parent: Node3D) -> Node3D:
	if parent == null or parent.has_node("Citadel"):
		return null
	var root := Node3D.new()
	root.name = "Citadel"
	parent.add_child(root)

	# Серые укрытия арены внутри крепости не нужны: их роль играют стены и руины.
	for i in range(1, 5):
		var cover := parent.get_node_or_null("Arena/Cover%d" % i)
		if cover != null:
			cover.queue_free()

	var tools := {}
	_walls(tools)
	_gate(tools)
	_keep(tools)
	_towers(tools)
	_ruins(tools)
	_nature(tools)
	_props(tools)
	_ground(tools)

	_commit(root, "CitadelStone", tools, ["stone", "stone_light"], true)
	_commit(root, "CitadelWood", tools, ["wood", "wood_light", "cloth", "metal"], true)
	_commit(root, "CitadelNature", tools, ["bark", "bark_dark", "leaves"], false)
	_commit(root, "CitadelRubble", tools, ["rubble", "ground"], false)

	_collision(root)
	_braziers(root)
	_lights(root)
	_chest(root)
	_npc(root)
	_low_sun(parent)
	return root


# --- НАБОР СЦЕНЫ --------------------------------------------------------------

## Крепостной периметр: зубчатые стены по четырём сторонам и западные ворота.
static func _walls(tools: Dictionary) -> void:
	for x in [-14.2, -7.1, 0.0, 7.1, 14.2]:
		_put(tools, DIR + "WallTowers_FirstAge.gltf", Vector3(x, 0.0, -11.7), 0.0, 3.6)
		_put(tools, DIR + "WallTowers_FirstAge.gltf", Vector3(x, 0.0, 11.7), PI, 3.6)
	for z in [-7.0, 0.0, 7.0]:
		_put(tools, DIR + "Wall_SecondAge.gltf", Vector3(19.4, 0.0, z), PI * 0.5, 3.6)
	# Западная стена разорвана воротами: два плеча с башнями на концах.
	for z in [-8.0, 8.0]:
		_put(tools, DIR + "WallTowers_FirstAge.gltf", Vector3(-19.4, 0.0, z), PI * 0.5, 3.6)


## Ворота: проездная арка WallTowers_Door и две сторожевые башни по бокам.
static func _gate(tools: Dictionary) -> void:
	_put(tools, DIR + "WallTowers_Door_FirstAge.gltf", Vector3(-19.3, 0.0, 0.0), PI * 0.5, 3.2)
	_put(tools, DIR + "WatchTower_FirstAge_Level2.gltf", Vector3(-18.9, 0.0, -4.2), 0.0, 4.0)
	_put(tools, DIR + "WatchTower_FirstAge_Level2.gltf", Vector3(-18.9, 0.0, 4.2), 0.0, 4.0)


## Ядро крепости: храм в центре и ратуша справа от него.
static func _keep(tools: Dictionary) -> void:
	_put(tools, DIR + "Temple_FirstAge_Level2.gltf", Vector3(-4.0, 0.0, -7.4), 0.0, 4.0)
	_put(tools, DIR + "TownCenter_FirstAge_Level2.gltf", Vector3(6.2, 0.0, -6.9), -0.20, 3.2)


## Две сторожевые башни в северных углах + разрушенное чудо на востоке.
static func _towers(tools: Dictionary) -> void:
	_put(tools, DIR + "WatchTower_FirstAge_Level2.gltf", Vector3(-16.9, 0.0, -9.8), 0.0, 5.6)
	_put(tools, DIR + "WatchTower_FirstAge_Level2.gltf", Vector3(17.4, 0.0, -9.8), 0.0, 5.6)
	_put(tools, DIR + "Wonder_FirstAge_Level1.gltf", Vector3(13.0, 0.0, -7.4), -0.35, 3.0)


## Разрушенные дома: часть утоплена в землю и повёрнута, чтобы читались руины.
static func _ruins(tools: Dictionary) -> void:
	_put(tools, DIR + "Houses_SecondAge_1_Level1.gltf", Vector3(-13.8, -0.18, -5.6), 0.40, 4.2)
	_put(tools, DIR + "Houses_SecondAge_1_Level1.gltf", Vector3(-14.2, -0.26, 6.4), -0.50, 4.4)
	_put(tools, DIR + "Houses_SecondAge_1_Level1.gltf", Vector3(13.6, -0.14, 5.4), 0.90, 4.2)
	_put(tools, DIR + "Houses_SecondAge_1_Level1.gltf", Vector3(-10.8, -0.30, -10.6), -0.20, 3.6)
	_put(tools, DIR + "Houses_SecondAge_1_Level1.gltf", Vector3(-8.5, -0.22, 10.0), 0.15, 3.6)
	# Основание ратуши: битые плиты у входа.
	for spot in [Vector3(-2.4, 0.02, -4.4), Vector3(8.4, 0.02, -4.6), Vector3(-4.6, 0.02, -3.8)]:
		_tool_box(tools, "stone", Vector3(1.6, 0.08, 0.7), spot, 0.22)


## Мёртвый сосновый лес и камни у стен.
static func _nature(tools: Dictionary) -> void:
	_put(tools, DIR + "Resource_PineTree_Group.gltf", Vector3(-11.8, 0.0, 9.9), 0.3, 3.4)
	_put(tools, DIR + "Resource_PineTree_Group.gltf", Vector3(11.5, 0.0, 10.4), -0.5, 3.2)
	_put(tools, DIR + "Resource_PineTree_Group.gltf", Vector3(-18.3, 0.0, -7.6), 0.8, 3.0)
	_put(tools, DIR + "Resource_PineTree_Group.gltf", Vector3(18.2, 0.0, -3.0), -0.2, 2.8)
	_put(tools, NAT + "DeadTree_1.gltf", Vector3(-16.4, 0.0, 9.4), 0.5, 1.1)
	_put(tools, NAT + "DeadTree_2.gltf", Vector3(15.8, 0.0, 8.4), -0.4, 1.0)
	_put(tools, NAT + "Bush.gltf", Vector3(-10.6, 0.0, 4.0), 0.0, 1.2)
	_put(tools, NAT + "Bush.gltf", Vector3(9.2, 0.0, 6.6), 0.0, 1.1)

	for spot in [
		Vector3(-18.2, 0.0, -3.0), Vector3(18.0, 0.0, 6.5),
		Vector3(-10.2, 0.0, 8.6), Vector3(4.0, 0.0, 10.6),
		Vector3(17.6, 0.0, -1.5), Vector3(-5.2, 0.0, 11.2),
	]:
		_put(tools, DIR + "Rock_Group.gltf", spot, 0.5, 1.8)
	for spot in [
		Vector3(-16.2, 0.0, 2.6), Vector3(15.6, 0.0, -1.0),
		Vector3(2.4, 0.0, 8.9), Vector3(-2.0, 0.0, -10.6),
	]:
		_put(tools, GRAVE + "rocks.glb", spot, 0.4, 1.7)


## Бочки, ящики и брёвна: следы брошенного обоза.
static func _props(tools: Dictionary) -> void:
	for spot in [
		Vector3(-15.0, 0.0, -2.7), Vector3(-15.2, 0.0, 2.3),
		Vector3(5.9, 0.0, 2.4), Vector3(-2.2, 0.0, 2.9),
		Vector3(9.6, 0.0, -1.6),
	]:
		_put(tools, DIR + "Barrel.gltf", spot, 0.3, 5.6)
	for spot in [
		Vector3(-15.5, 0.0, -3.2), Vector3(5.4, 0.0, 2.9),
		Vector3(-1.7, 0.0, 3.3), Vector3(9.9, 0.0, -2.1),
	]:
		_put(tools, DIR + "Crate.gltf", spot, -0.2, 5.4)


## Каменная дорога от ворот к храму и круглый двор перед ним.
static func _ground(tools: Dictionary) -> void:
	var road := PlaneMesh.new()
	road.size = Vector2(17.6, 3.4)
	_tool_mesh(tools, "ground", road, Transform3D(Basis(), Vector3(-10.2, 0.018, 0.0)))
	var court := CylinderMesh.new()
	court.top_radius = 5.6
	court.bottom_radius = 5.6
	court.height = 0.014
	court.radial_segments = 28
	court.rings = 1
	_tool_mesh(tools, "ground", court, Transform3D(Basis(), Vector3(0.0, 0.020, 0.4)))
	var side := PlaneMesh.new()
	side.size = Vector2(3.2, 6.4)
	_tool_mesh(tools, "ground", side, Transform3D(Basis(Vector3.UP, 0.16), Vector3(2.6, 0.022, 5.2)))


# --- СЛИЯНИЕ ГЕОМЕТРИИ --------------------------------------------------------

static func _put(tools: Dictionary, path: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("CitadelBuilder: missing " + path)
		return
	var inst := ps.instantiate()
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale), pos)
	_collect(tools, inst, xf, path)
	inst.free()


static func _collect(tools: Dictionary, node: Node, xf: Transform3D, path: String) -> void:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				var mat: Material = mi.get_surface_override_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat == null:
					mat = mi.material_override
				var mat_name := _material_name(mat)
				var cat := ""
				var fname := path.get_file().to_lower()
				# У сосен материал Green — это хвоя, а ствол всегда surface 0.
				if fname.begins_with("resource_pinetree"):
					cat = "leaves" if s == 1 else "bark_dark"
				elif fname.begins_with("rock_group") or fname.begins_with("rocks"):
					cat = "rubble"
				elif fname.begins_with("deadtree"):
					cat = "bark_dark"
				elif fname.begins_with("bush"):
					cat = "leaves"
				else:
					cat = _category(mat_name, path)
				var st := _tool(tools, cat)
				st.append_from(mi.mesh, s, t)
	for c in node.get_children():
		_collect(tools, c, t, path)


static func _tool(tools: Dictionary, cat: String) -> SurfaceTool:
	if tools.has(cat):
		return tools[cat] as SurfaceTool
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tools[cat] = st
	return st


static func _tool_mesh(tools: Dictionary, cat: String, mesh: Mesh, xf: Transform3D) -> void:
	if mesh == null:
		return
	var st := _tool(tools, cat)
	st.append_from(mesh, 0, xf)


static func _tool_box(tools: Dictionary, cat: String, size: Vector3, pos: Vector3, yaw: float) -> void:
	var box := BoxMesh.new()
	box.size = size
	_tool_mesh(tools, cat, box, Transform3D(Basis(Vector3.UP, yaw), pos))


static func _material_name(mat: Material) -> String:
	if mat == null:
		return ""
	return mat.resource_name


## Категория по имени материала пака. baseColorFactor у моделей RTS не нужен:
## крепость перекрашивается в холодный cel-камень и тёмное дерево.
static func _category(mat_name: String, path: String) -> String:
	var n := mat_name.to_lower()
	if n.contains("stone_light") or n.contains("wall_light"):
		return "stone_light"
	if n.contains("stone") or n.contains("wall"):
		return "stone"
	if n.contains("wood_light"):
		return "wood_light"
	if n.contains("wood"):
		return "wood"
	if n.contains("metal"):
		return "metal"
	if n.contains("green") or n.contains("main") or n.contains("fabric") or n.contains("cloth"):
		return "cloth"
	if n.contains("leaf") or n.contains("bark"):
		return "leaves" if n.contains("leaf") else "bark_dark"
	var file := path.get_file().to_lower()
	if file.contains("rock") or file.contains("grave") or file.contains("stone"):
		return "rubble"
	if file.contains("tree"):
		return "bark_dark"
	return "stone"


static func _commit(root: Node3D, node_name: String, tools: Dictionary, cats: Array, cast_shadow := false) -> MeshInstance3D:
	var mesh := ArrayMesh.new()
	for cat in cats:
		if not tools.has(cat):
			continue
		var st: SurfaceTool = tools[cat]
		if st == null:
			continue
		var arrays := st.commit_to_arrays()
		if arrays.is_empty() or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var idx := mesh.get_surface_count()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(idx, _material(str(cat)))
		tools.erase(cat)
	if mesh.get_surface_count() == 0:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _material(cat: String) -> ShaderMaterial:
	if _mats.has(cat):
		return _mats[cat]
	var m: ShaderMaterial
	match cat:
		"stone":
			m = Cel.material("stone", Color(0.62, 0.60, 0.68), 0.86, 0.22, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"stone_light":
			m = Cel.material("stone", Color(0.80, 0.78, 0.86), 0.80, 0.26, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"wood":
			m = Cel.material("wood", Color(0.48, 0.40, 0.38), 0.90, 0.80, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"wood_light":
			m = Cel.material("wood", Color(0.66, 0.55, 0.47), 0.86, 1.05, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"cloth":
			m = Cel.material("cloth", Color(0.44, 0.24, 0.34), 0.82, 0.90, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"metal":
			m = Cel.material("metal", Color(0.68, 0.66, 0.74), 0.90, 0.78, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"bark":
			m = Cel.textured(load(NAT + "textures/birch_bark.jpg") as Texture2D, Color(0.62, 0.58, 0.66), 0.90, false, 0.0, true)
		"bark_dark":
			m = Cel.textured(load(NAT + "textures/normal_bark.jpg") as Texture2D, Color(0.42, 0.38, 0.44), 0.94, false, 0.0, true)
		"leaves":
			m = Cel.textured(load(NAT + "textures/birch_leaves.png") as Texture2D, Color(0.34, 0.46, 0.46), 0.92, false, 0.0, true, 0.35)
		"rubble":
			m = Cel.material("stone", Color(0.46, 0.44, 0.50), 0.86, 0.20, false, 3.0, 0.16, true, Vector2.ONE, true, true, true)
		"ground":
			m = Cel.material("paint", Color(0.32, 0.30, 0.38), 0.55, 1.40, false, 3.0, 0.12, true, Vector2.ONE, true, true, true)
		_:
			m = Cel.material("paint", Color(0.74, 0.72, 0.80), 0.50, 1.20, false, 3.0, 0.14, true, Vector2.ONE, true, true, true)
	# Копия, чтобы не менять закэшированный материал Cel из других сцен.
	var own := m.duplicate() as ShaderMaterial
	own.set_shader_parameter("fog_density", 0.022 if Settings.fog else 0.0)
	own.set_shader_parameter("fog_color", FOG)
	own.set_shader_parameter("warm_light_pos", Vector3(-13.8, 1.4, 0.0))
	own.set_shader_parameter("warm_light_color", Color(1.0, 0.58, 0.28))
	own.set_shader_parameter("warm_light_range", 12.0)
	own.set_shader_parameter("warm_light_energy", 0.18)
	_mats[cat] = own
	return own


# --- ДОПОЛНИТЕЛЬНЫЕ НОДЫ ------------------------------------------------------

## Коллизии зданий и стен. Визуал слит в ArrayMesh, поэтому препятствия живут
## отдельными коробками; границы арены (arena.tscn) не меняются.
static func _collision(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "CitadelCollision"
	root.add_child(body)
	var boxes := [
		# Крепостной периметр.
		[Vector3(0.0, 0.0, -11.7), Vector3(39.4, 2.4, 0.8)],
		[Vector3(0.0, 0.0, 11.7), Vector3(39.4, 2.4, 0.8)],
		[Vector3(19.4, 0.0, 0.0), Vector3(0.8, 2.4, 23.4)],
		[Vector3(-19.4, 0.0, 0.0), Vector3(0.8, 2.6, 23.4)],
		# Храм, ратуша, башни, чудо и руины домов.
		[Vector3(-4.0, 0.0, -7.4), Vector3(7.4, 10.0, 7.4)],
		[Vector3(6.2, 0.0, -6.9), Vector3(4.4, 4.4, 4.4)],
		[Vector3(-16.9, 0.0, -9.8), Vector3(3.2, 8.6, 3.2)],
		[Vector3(17.4, 0.0, -9.8), Vector3(3.2, 8.6, 3.2)],
		[Vector3(-18.9, 0.0, -4.2), Vector3(2.4, 6.2, 2.4)],
		[Vector3(-18.9, 0.0, 4.2), Vector3(2.4, 6.2, 2.4)],
		[Vector3(13.0, 0.0, -7.4), Vector3(4.2, 5.4, 4.2)],
		[Vector3(-13.8, 0.0, -5.6), Vector3(4.0, 3.8, 4.0)],
		[Vector3(-14.2, 0.0, 6.4), Vector3(4.2, 3.8, 4.2)],
		[Vector3(13.6, 0.0, 5.4), Vector3(4.0, 3.6, 4.0)],
		[Vector3(-10.8, 0.0, -10.6), Vector3(3.6, 3.2, 3.6)],
		[Vector3(-8.5, 0.0, 10.0), Vector3(3.6, 3.4, 3.6)],
	]
	for b in boxes:
		var shape := BoxShape3D.new()
		shape.size = b[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = b[0] + Vector3(0.0, float(b[1].y) * 0.5, 0.0)
		body.add_child(cs)


## Пять жаровен: тёплые точки у ворот и перед храмом. Свет дают только две,
## остальные — emissive-уголь, чтобы не выходить за бюджет OmniLight3D.
static func _braziers(root: Node3D) -> void:
	var spots := [
		Vector3(-13.8, 0.0, -2.9), Vector3(-13.8, 0.0, 2.9),
		Vector3(5.8, 0.0, -3.0), Vector3(5.8, 0.0, 3.0),
		Vector3(0.0, 0.0, -3.4),
	]
	var bowls: Array = []
	var coals: Array = []
	for s in spots:
		bowls.append(Transform3D(Basis(), s))
		coals.append(Transform3D(Basis(), s + Vector3(0.0, 1.02, 0.0)))
	EnvKit._multi(root, "CitadelBraziers", EnvKit.brazier_mesh(), EnvKit.metal_material("citadel"), bowls)
	EnvKit._multi(root, "CitadelCoals", EnvKit.sphere(0.32, 0.20, 6, 3), EnvKit.emissive(Color(1.0, 0.55, 0.22), 1.8, 0.94), coals)


static func _lights(root: Node3D) -> void:
	_flicker(root, "GateFireA", Vector3(-13.8, 1.3, -2.9), Color(1.0, 0.56, 0.26), 0.95, 8.5)
	_flicker(root, "GateFireB", Vector3(-13.8, 1.3, 2.9), Color(1.0, 0.56, 0.26), 0.95, 8.5)


static func _flicker(root: Node3D, node_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var flicker := PropFlicker.new()
	flicker.name = node_name
	root.add_child(flicker)
	flicker.position = pos
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	flicker.add_child(light)
	flicker.light = light
	flicker.base_energy = energy


static func _static_light(root: Node3D, node_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	root.add_child(light)


static func _chest(root: Node3D) -> void:
	var chest := LootChest.new()
	chest.name = "CitadelLootChest"
	root.add_child(chest)
	chest.position = Vector3(8.8, 0.09, 1.8)
	chest.rotation.y = -PI * 0.15


## Один выживший дух у западных ворот: две реплики и подсказка про сундук.
static func _npc(root: Node3D) -> void:
	var npc := DungeonNpc.new()
	npc.name = "CitadelGhost"
	npc.variant = "citadel"
	npc.model_path = "res://assets_src/thirdparty/cave/graveyard/character-ghost.glb"
	npc.spirit_name = "Страж ворот"
	npc.tint = Color(0.60, 0.84, 0.92)
	root.add_child(npc)
	npc.position = Vector3(-15.2, 0.0, -1.6)


## Низкая холодная луна: длинные синие тени поперёк двора.
static func _low_sun(parent: Node3D) -> void:
	var sun := parent.find_child("Sun", true, false) as DirectionalLight3D
	if sun == null:
		return
	sun.rotation_degrees = Vector3(-21.0, -34.0, 0.0)
	sun.light_energy = 0.82
	sun.light_specular = 0.16
