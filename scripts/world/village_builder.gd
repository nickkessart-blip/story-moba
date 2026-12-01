class_name VillageBuilder
extends RefCounted
## «Деревня под пеплом»: дома/рынок/ферма/стены из Ultimate Fantasy RTS,
## могильники Kenney Graveyard и деревья уже подключённой Quaternius nature.
## Статика слита в 3 ArrayMesh (здания/ферма/деревья) по категориям материалов,
## поэтому деревня — это единицы draw call, а не сотни нод.
## Ветка вызывается только для mission_id == "ash_village"; арены/катакомбы/пещеру
## и границы арены не трогаем.

const DIR := "res://assets_src/thirdparty/village/"
const GRAVE := DIR + "graveyard/"
const NAT := "res://assets_src/thirdparty/environment/nature/"

const FOG := Color(0.24, 0.15, 0.13)

static var _mats: Dictionary = {}


static func build(parent: Node3D) -> Node3D:
	if parent == null or parent.has_node("Village"):
		return null
	var root := Node3D.new()
	root.name = "Village"
	parent.add_child(root)

	# Серые укрытия арены в деревне не нужны: их роль играют дома и рынок.
	for i in range(1, 5):
		var cover := parent.get_node_or_null("Arena/Cover%d" % i)
		if cover != null:
			cover.queue_free()

	var tools := {}
	_houses(tools)
	_market_and_props(tools)
	_farm(tools)
	_trees(tools)
	_backdrop(tools)
	_ground(tools)

	_commit(root, "VillageBuildings", tools, [
		"wood", "wood_light", "stone", "stone_light", "cloth", "metal", "misc",
	], true)
	_commit(root, "VillageFarm", tools, ["crop", "ground"], false)
	_commit(root, "VillageTrees", tools, ["bark", "bark_dark", "leaves"], false)

	_detailed_props(root)
	_collision(root)
	_lights(root)
	_chest(root)
	_npcs(root)
	var quest := RescueQuest.new()
	quest.name = "RescueQuest"
	root.add_child(quest)
	_low_sun(parent)
	EnvKit._ash(root, 26)
	return root


# --- НАБОР СЦЕНЫ --------------------------------------------------------------

static func _houses(tools: Dictionary) -> void:
	# Северный ряд: четыре дома + мельница. Южный: три дома, рынок и амбар.
	_put(tools, DIR + "Houses_FirstAge_1_Level1.gltf", Vector3(-14.2, 0.0, -9.3), 0.0, 5.6)
	_put(tools, DIR + "Houses_FirstAge_1_Level3.gltf", Vector3(-7.6, 0.0, -9.4), 0.0, 5.6)
	_put(tools, DIR + "Houses_FirstAge_2_Level1.gltf", Vector3(-0.6, 0.0, -9.2), 0.0, 5.6)
	_put(tools, DIR + "Houses_FirstAge_3_Level2.gltf", Vector3(6.6, 0.0, -9.0), 0.0, 4.4)
	_put(tools, DIR + "Windmill_FirstAge.gltf", Vector3(14.6, 0.0, -9.0), 0.0, 4.4)

	_put(tools, DIR + "Houses_FirstAge_1_Level2.gltf", Vector3(-15.0, 0.0, 9.2), PI, 5.4)
	_put(tools, DIR + "Houses_FirstAge_3_Level1.gltf", Vector3(-8.0, 0.0, 9.3), PI, 4.6)
	_put(tools, DIR + "Storage_FirstAge_Level1.gltf", Vector3(13.4, 0.0, 9.0), PI, 4.2)

	# Частокол по краям: закрывает стыки домов и старую серую стену арены.
	for x in [-18.5, -11.5, -4.5, 2.5, 9.5, 16.5]:
		_put(tools, DIR + "Wall_FirstAge.gltf", Vector3(x, 0.0, -11.6), 0.0, 4.2)
		_put(tools, DIR + "Wall_FirstAge.gltf", Vector3(x, 0.0, 11.7), 0.0, 4.2)


static func _market_and_props(tools: Dictionary) -> void:
	_put(tools, DIR + "Market_FirstAge_Level1.gltf", Vector3(-0.8, 0.0, 8.8), 0.0, 4.4)

	# Бочки/ящики/брёвна у домов и рынка.
	for spot in [
		Vector3(-11.7, 0.0, -6.3), Vector3(-11.1, 0.0, -5.6),
		Vector3(-3.6, 0.0, 5.4), Vector3(8.5, 0.0, 5.3),
	]:
		_put(tools, DIR + "Barrel.gltf", spot, 0.0, 6.0)
	_put(tools, DIR + "Crate.gltf", Vector3(-12.5, 0.0, -6.7), 0.5, 6.0)
	_put(tools, DIR + "Crate.gltf", Vector3(-3.1, 0.0, 5.9), -0.3, 5.4)
	_put(tools, DIR + "Crate.gltf", Vector3(8.9, 0.0, 5.7), 0.2, 5.4)
	_put(tools, DIR + "Logs.gltf", Vector3(-17.2, 0.0, -6.0), 0.4, 1.9)
	_put(tools, DIR + "Logs.gltf", Vector3(16.9, 0.0, 3.6), -0.25, 1.7)


static func _farm(tools: Dictionary) -> void:
	for z in [-5.9, -4.5]:
		_put(tools, DIR + "Farm_FirstAge_Level1.gltf", Vector3(14.0, 0.0, z), 0.0, 4.8)
		_put(tools, DIR + "Farm_FirstAge_Level1_Wheat.gltf", Vector3(14.0, 0.015, z), 0.0, 4.8)


## Текстурированные модели (Kenney) не сливаем: у них общий colormap, и
## перекраска в cel-материал по категории убивает рисунок. Держим их отдельными
## нодами с оригинальным albedo, чтобы дерево/камень/повозка читались.
static func _detailed_props(root: Node3D) -> void:
	var holder := Node3D.new()
	holder.name = "VillageProps"
	root.add_child(holder)

	_asset(holder, DIR + "fountain-round.glb", Vector3(1.6, 0.0, 4.6), 0.35, 1.9)
	_asset(holder, DIR + "fountain-round-detail.glb", Vector3(1.6, 0.0, 4.6), 0.35, 1.9)
	_asset(holder, DIR + "cart.glb", Vector3(-16.6, 0.0, -3.3), 0.32, 2.0)

	var graves := [
		["grave.glb", Vector3(-19.45, 0.0, -11.1), 0.10, 1.5],
		["gravestone-cross.glb", Vector3(-18.7, 0.0, -11.2), -0.15, 1.8],
		["gravestone-wide.glb", Vector3(-18.0, 0.0, -11.1), 0.05, 1.7],
		["gravestone-broken.glb", Vector3(-19.4, 0.0, -10.1), 0.30, 1.8],
		["cross-wood.glb", Vector3(-18.7, 0.0, -10.2), -0.2, 1.7],
		["gravestone-decorative.glb", Vector3(-18.0, 0.0, -10.1), 0.0, 1.6],
		["coffin.glb", Vector3(-17.5, 0.0, -11.3), 0.55, 1.5],
	]
	for g in graves:
		_asset(holder, GRAVE + String(g[0]), g[1], float(g[2]), float(g[3]))

	for x in [10.8, 12.3, 13.8, 15.3, 16.8]:
		_asset(holder, GRAVE + "fence.glb", Vector3(x, 0.0, -3.5), 0.0, 1.6)
	_asset(holder, GRAVE + "fence.glb", Vector3(10.2, 0.0, -4.5), PI * 0.5, 1.6)
	_asset(holder, GRAVE + "fence.glb", Vector3(17.3, 0.0, -4.5), PI * 0.5, 1.6)

	_asset(holder, GRAVE + "rocks.glb", Vector3(-17.3, 0.0, -10.0), 0.4, 1.8)
	for x in [-19.9, -18.4, -16.9]:
		_asset(holder, GRAVE + "iron-fence.glb", Vector3(x, 0.0, -11.8), 0.0, 1.9)
	_asset(holder, GRAVE + "iron-fence.glb", Vector3(-16.4, 0.0, -10.9), PI * 0.5, 1.9)


static func _asset(parent: Node3D, path: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("VillageBuilder: missing " + path)
		return
	var inst := ps.instantiate() as Node3D
	if inst == null:
		return
	parent.add_child(inst)
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = Vector3.ONE * scale
	NodeAvatar.dress_meshes(inst, Color.WHITE)
	for n in inst.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _trees(tools: Dictionary) -> void:
	var trees := [
		["BirchTree_1", Vector3(-19.0, 0.0, -7.6), 0.3, 1.00],
		["BirchTree_2", Vector3(-19.1, 0.0, -1.0), -0.4, 0.90],
		["DeadTree_1", Vector3(-18.9, 0.0, 10.9), 0.2, 0.85],
		["BirchTree_1", Vector3(18.9, 0.0, -6.9), -0.6, 0.95],
		["DeadTree_2", Vector3(18.7, 0.0, 0.4), 0.7, 0.85],
		["BirchTree_2", Vector3(18.6, 0.0, 7.2), 0.1, 0.90],
		["BirchTree_1", Vector3(3.0, 0.0, -11.3), -0.3, 0.95],
		["BirchTree_2", Vector3(10.5, 0.0, 11.2), 0.4, 0.90],
	]
	for t in trees:
		_put(tools, NAT + String(t[0]) + ".gltf", t[1], float(t[2]), float(t[3]))

	for spot in [
		Vector3(-16.6, 0.0, -5.6), Vector3(16.8, 0.0, -2.2),
		Vector3(9.0, 0.0, 5.0), Vector3(-2.4, 0.0, 11.0),
	]:
		_put(tools, NAT + "Bush.gltf", spot, 0.0, 1.3)
	for spot in [
		Vector3(18.4, 0.0, 4.4), Vector3(-17.4, 0.0, 10.7),
		Vector3(3.0, 0.0, -10.9),
	]:
		_put(tools, GRAVE + "rocks.glb", spot, 0.5, 2.1)
	_put(tools, GRAVE + "rocks-tall.glb", Vector3(-17.6, 0.0, 2.6), 0.0, 1.4)


## Дальние пепельные горы за стеной: только силуэт для горизонта, без коллизии.
static func _backdrop(tools: Dictionary) -> void:
	_put(tools, DIR + "Mountain_Group_1.gltf", Vector3(0.0, -0.3, -19.5), 0.2, 3.0)
	_put(tools, DIR + "Mountain_Group_1.gltf", Vector3(-24.0, -0.3, 6.0), 1.4, 2.4)


static func _ground(tools: Dictionary) -> void:
	var road := PlaneMesh.new()
	road.size = Vector2(39.0, 3.6)
	_tool_mesh(tools, "ground", road, Transform3D(Basis(), Vector3(0.0, 0.018, 0.0)))
	var plaza := CylinderMesh.new()
	plaza.top_radius = 5.2
	plaza.bottom_radius = 5.2
	plaza.height = 0.016
	plaza.radial_segments = 28
	plaza.rings = 1
	_tool_mesh(tools, "ground", plaza, Transform3D(Basis(), Vector3(0.0, 0.020, 0.0)))
	var yard := PlaneMesh.new()
	yard.size = Vector2(4.2, 3.6)
	_tool_mesh(tools, "ground", yard, Transform3D(Basis(), Vector3(14.0, 0.022, -5.0)))
	_tool_mesh(tools, "ground", yard, Transform3D(Basis(Vector3.UP, 0.5), Vector3(-16.6, 0.022, -3.3)))


# --- ПРОЦЕДУРНЫЕ ПРОПЫ --------------------------------------------------------

static func _add_well(tools: Dictionary, pos: Vector3) -> void:
	var ring := CylinderMesh.new()
	ring.top_radius = 1.05
	ring.bottom_radius = 1.12
	ring.height = 0.85
	ring.radial_segments = 12
	ring.rings = 1
	_tool_mesh(tools, "stone_light", ring, Transform3D(Basis(), pos + Vector3(0.0, 0.42, 0.0)))

	var water := CylinderMesh.new()
	water.top_radius = 0.86
	water.bottom_radius = 0.86
	water.height = 0.02
	water.radial_segments = 16
	water.rings = 1
	_tool_mesh(tools, "ground", water, Transform3D(Basis(), pos + Vector3(0.0, 0.83, 0.0)))

	for side in [-1.0, 1.0]:
		var post := BoxMesh.new()
		post.size = Vector3(0.16, 2.1, 0.16)
		_tool_mesh(tools, "wood", post, Transform3D(Basis(), pos + Vector3(0.88 * float(side), 1.05, 0.0)))
	var beam := BoxMesh.new()
	beam.size = Vector3(2.1, 0.14, 0.14)
	_tool_mesh(tools, "wood", beam, Transform3D(Basis(), pos + Vector3(0.0, 2.08, 0.0)))
	for side in [-1.0, 1.0]:
		var roof := BoxMesh.new()
		roof.size = Vector3(2.3, 0.09, 0.82)
		_tool_mesh(tools, "wood_light", roof, Transform3D(
			Basis(Vector3.BACK, 0.42 * float(side)), pos + Vector3(0.0, 2.52, 0.36 * float(side))
		))
	var bucket := BoxMesh.new()
	bucket.size = Vector3(0.30, 0.30, 0.30)
	_tool_mesh(tools, "metal", bucket, Transform3D(Basis(), pos + Vector3(0.0, 1.55, 0.0)))


static func _add_cart(tools: Dictionary, pos: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var bed := BoxMesh.new()
	bed.size = Vector3(1.9, 0.18, 1.05)
	_tool_mesh(tools, "wood", bed, Transform3D(basis, pos + Vector3(0.0, 0.72, 0.0)))
	for side in [-1.0, 1.0]:
		var wheel := CylinderMesh.new()
		wheel.top_radius = 0.52
		wheel.bottom_radius = 0.52
		wheel.height = 0.14
		wheel.radial_segments = 10
		wheel.rings = 1
		var wb := basis * Basis(Vector3.BACK, PI * 0.5)
		_tool_mesh(tools, "wood_light", wheel, Transform3D(
			wb, pos + basis * Vector3(0.0, 0.55, 0.62 * float(side))
		))
	for side in [-1.0, 1.0]:
		var shaft := BoxMesh.new()
		shaft.size = Vector3(1.5, 0.10, 0.10)
		var sb := basis * Basis(Vector3.UP, 0.10 * float(side))
		_tool_mesh(tools, "wood", shaft, Transform3D(
			sb, pos + basis * Vector3(1.45, 0.58, 0.32 * float(side))
		))
	_put(tools, DIR + "Crate.gltf", pos + basis * Vector3(-0.15, 0.88, 0.0), yaw + 0.25, 5.2)
	_put(tools, DIR + "Barrel.gltf", pos + basis * Vector3(0.62, 0.82, 0.0), yaw, 5.6)


# --- СЛИЯНИЕ ГЕОМЕТРИИ --------------------------------------------------------

static func _put(tools: Dictionary, path: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> void:
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("VillageBuilder: missing " + path)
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
				if mat is BaseMaterial3D:
					var albedo := (mat as BaseMaterial3D).albedo_texture
					if albedo != null:
						mat_name += " " + albedo.resource_path.get_file()
				var cat := ""
				var fname := path.get_file().to_lower()
				# У импортированных деревьев материалы иногда теряются: surface 0 — кора,
				# surface 1 — листва. Это стабильнее, чем пустой material name.
				if fname.begins_with("birch") or fname.begins_with("maple"):
					cat = "leaves" if s == 1 else "bark"
				elif fname.begins_with("deadtree") or fname.begins_with("normaltree"):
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


static func _material_name(mat: Material) -> String:
	if mat == null:
		return ""
	return mat.resource_name


## Категория по имени материала пака; Kenney Graveyard использует один colormap,
## поэтому там категория берётся из имени файла.
static func _category(mat_name: String, path: String) -> String:
	var n := mat_name.to_lower()
	var fname := path.get_file().to_lower()
	# Мёртвые/обычные деревья не должны использовать белую берёзовую кору.
	if fname.contains("deadtree") or n.contains("normal"):
		return "bark_dark"
	if n.contains("leaf"):
		return "leaves"
	if n.contains("bark"):
		return "bark"
	if n.contains("wheat"):
		return "crop"
	if n.contains("dirt"):
		return "ground"
	if n.contains("metal"):
		return "metal"
	if n.contains("stone"):
		return "stone_light" if n.contains("light") else "stone"
	if n.contains("wood"):
		return "wood_light" if n.contains("light") else "wood"
	if n.contains("fabric") or n.contains("cloth"):
		return "cloth"
	if n.contains("green") or n.contains("yellow") or n.contains("red"):
		return "cloth"
	if n.contains("gold") or n.contains("white") or n.contains("main"):
		return "misc"
	var file := path.get_file().to_lower()
	if file.contains("iron-fence"):
		return "metal"
	if file.contains("fence") or file.contains("cross-wood") or file.contains("coffin"):
		return "wood"
	if file.contains("grave") or file.contains("rock") or file.contains("stone"):
		return "stone"
	if file.contains("bush"):
		return "leaves"
	if file.contains("tree"):
		return "bark"
	return "misc"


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
		"wood":
			m = Cel.material("wood", Color(0.80, 0.60, 0.42), 0.88, 0.85, false, 3.0, 0.16, true, Vector2.ONE, true, true)
		"wood_light":
			m = Cel.material("wood", Color(1.0, 0.88, 0.66), 0.82, 1.10, false, 3.0, 0.16, true, Vector2.ONE, true, true)
		"stone":
			m = Cel.material("stone", Color(0.68, 0.64, 0.59), 0.82, 0.20, false, 3.0, 0.16, true, Vector2.ONE, true, true)
		"stone_light":
			m = Cel.material("stone", Color(0.88, 0.82, 0.72), 0.78, 0.26, false, 3.0, 0.16, true, Vector2.ONE, true, true)
		"cloth":
			m = Cel.material("cloth", Color(0.82, 0.32, 0.25), 0.80, 0.90, false, 3.0, 0.16, true, Vector2.ONE, true, true)
		"metal":
			m = Cel.material("metal", Color(0.75, 0.68, 0.58), 0.88, 0.80, false, 3.0, 0.16, true, Vector2.ONE, true, true)
		"crop":
			m = Cel.material("paint", Color(0.94, 0.78, 0.40), 0.55, 0.90, false, 3.0, 0.14, true, Vector2.ONE, true, true)
		"ground":
			m = Cel.material("paint", Color(0.46, 0.39, 0.31), 0.45, 1.40, false, 3.0, 0.12, true, Vector2.ONE, true, true, true)
		"bark":
			m = Cel.textured(load(NAT + "textures/birch_bark.jpg") as Texture2D, Color(0.82, 0.72, 0.60), 0.90, false, 0.0, true)
		"bark_dark":
			m = Cel.textured(load(NAT + "textures/normal_bark.jpg") as Texture2D, Color(0.52, 0.45, 0.40), 0.94, false, 0.0, true)
		"leaves":
			m = Cel.textured(load(NAT + "textures/birch_leaves.png") as Texture2D, Color(0.66, 0.66, 0.50), 0.92, false, 0.0, true, 0.35)
		_:
			m = Cel.material("paint", Color(0.96, 0.90, 0.80), 0.50, 1.20, false, 3.0, 0.14, true, Vector2.ONE, true, true)
	# Копия, чтобы не менять закэшированный материал Cel из других сцен.
	var own := m.duplicate() as ShaderMaterial
	own.set_shader_parameter("fog_density", 0.016 if Settings.fog else 0.0)
	own.set_shader_parameter("fog_color", FOG)
	own.set_shader_parameter("warm_light_pos", Vector3(1.6, 2.4, 4.6))
	own.set_shader_parameter("warm_light_color", Color(1.0, 0.62, 0.34))
	own.set_shader_parameter("warm_light_range", 10.0)
	own.set_shader_parameter("warm_light_energy", 0.22)
	_mats[cat] = own
	return own


# --- ДОПОЛНИТЕЛЬНЫЕ НОДЫ ------------------------------------------------------

## Простые коробки-коллизии: герой не проходит сквозь дома и рынок.
## Визуал слит в ArrayMesh, поэтому коллизия живёт отдельным StaticBody3D.
static func _collision(root: Node3D) -> void:
	var body := StaticBody3D.new()
	body.name = "VillageCollision"
	root.add_child(body)
	var boxes := [
		[Vector3(-14.2, 0.0, -9.3), Vector3(4.9, 3.4, 4.3)],
		[Vector3(-7.6, 0.0, -9.4), Vector3(4.9, 3.4, 6.6)],
		[Vector3(-0.6, 0.0, -9.2), Vector3(5.1, 3.4, 6.6)],
		[Vector3(6.6, 0.0, -9.0), Vector3(5.8, 3.2, 6.4)],
		[Vector3(14.6, 0.0, -9.0), Vector3(5.9, 3.2, 2.9)],
		[Vector3(-15.0, 0.0, 9.2), Vector3(4.9, 3.2, 6.4)],
		[Vector3(-8.0, 0.0, 9.3), Vector3(3.1, 2.8, 3.0)],
		[Vector3(-0.8, 0.0, 8.8), Vector3(7.1, 2.6, 5.4)],
		[Vector3(6.0, 0.0, 9.2), Vector3(4.6, 3.0, 6.2)],
		[Vector3(13.4, 0.0, 9.0), Vector3(5.9, 3.2, 6.2)],
	]
	for b in boxes:
		var shape := BoxShape3D.new()
		shape.size = b[1]
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.position = b[0] + Vector3(0.0, float(b[1].y) * 0.5, 0.0)
		body.add_child(cs)


static func _lights(root: Node3D) -> void:
	# Три тёплых пятна: рынок, колодец и дом у площади. Без теней.
	_static_light(root, "MarketLantern", Vector3(-0.8, 2.6, 6.6), Color(1.0, 0.62, 0.30), 1.05, 9.5)
	var flicker := PropFlicker.new()
	flicker.name = "WellFire"
	root.add_child(flicker)
	flicker.position = Vector3(1.6, 1.0, 3.2)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.50, 0.22)
	light.light_energy = 0.85
	light.omni_range = 7.0
	light.omni_attenuation = 1.25
	light.shadow_enabled = false
	flicker.add_child(light)
	flicker.light = light
	flicker.base_energy = 0.85
	_static_light(root, "HouseGlow", Vector3(-12.0, 2.1, -6.0), Color(1.0, 0.66, 0.38), 0.75, 7.5)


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
	chest.name = "VillageLootChest"
	root.add_child(chest)
	chest.position = Vector3(13.8, 0.09, 1.2)
	chest.rotation.y = PI * 0.75


static func _npcs(root: Node3D) -> void:
	var villagers := [
		{
			"node": "VillagerMiller", "name": "Мельник Тарн",
			"pos": Vector3(-10.8, 0.0, -6.3), "tint": Color(1.0, 0.86, 0.66), "model": "villager_m",
			"a": "Пепел засыпал жернова, но мельница ещё стоит. Барон пришёл с севера, когда сеяли.",
			"b": "Вампиры боятся света и тесноты. Держись домов, не выходи на открытую площадь.",
			"hint": "Подсказка: вампиры слабее у стен домов. За бароном — сундук.",
			"reward": 3,
		},
		{
			"node": "VillagerHerbalist", "name": "Травница Ойла",
			"pos": Vector3(-4.6, 0.0, -5.4), "tint": Color(0.86, 1.0, 0.78), "model": "villager_f",
			"a": "Я спрятала детей в подполе. Скелеты ходят по двору и считают шаги.",
			"b": "Кости ломаются от любого удара. Зомби медленнее — не дай им окружить тебя.",
			"hint": "Подсказка: сначала снимай скелетов, потом бей медленных зомби.",
			"reward": 2,
		},
		{
			"node": "VillagerSmith", "name": "Кузнец Брен",
			"pos": Vector3(-16.4, 0.0, -5.9), "tint": Color(1.0, 0.74, 0.62), "model": "villager_m",
			"a": "Мой горн погас, когда они пришли. Я успел спрятать угли — держи, они тёплые.",
			"b": "Пепельный барон держит сундук у восточной фермы. Сначала сними его свиту.",
			"hint": "Подсказка: сундук за бароном на востоке. Открывается по F.",
			"reward": 3,
		},
	]
	for v in villagers:
		var npc := DungeonNpc.new()
		npc.name = String(v["node"])
		npc.variant = "village"
		npc.spirit_name = String(v["name"])
		npc.tint = v["tint"]
		npc.npc_model = String(v.get("model", "villager_m"))
		npc.reward_embers = int(v["reward"])
		npc.line_a = String(v["a"])
		npc.line_b = String(v["b"])
		npc.hint_text = String(v["hint"])
		root.add_child(npc)
		npc.position = v["pos"]


## Низкое пепельное солнце: свет идёт почти вдоль горизонта с юго-запада.
static func _low_sun(parent: Node3D) -> void:
	var sun := parent.find_child("Sun", true, false) as DirectionalLight3D
	if sun == null:
		return
	sun.rotation_degrees = Vector3(-24.0, -42.0, 0.0)
	sun.light_energy = 0.92
	sun.light_specular = 0.18
