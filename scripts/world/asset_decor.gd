class_name AssetDecor
extends RefCounted
## CC0-декор хаба и арены: дома/башня/рынок/мельница (Quaternius Ultimate Fantasy RTS)
## и деревья/кусты (Quaternius Ultimate Stylized Nature).
##
## Модели RTS — плоские vertex-color меши без UV, поэтому все поверхности модели
## сливаются в один ArrayMesh, цвет материала запекается в COLOR, а сверху лежит
## один общий cel-материал проекта (paint-текстура + rim). Это 1 draw call на
## здание вместо 2–4 и никакого PBR.
## Деревья/камни идут через MultiMesh (ствол/листва — две поверхности у дерева),
## повторяющиеся пропы — одним merged-кластером у костра.

const DIR := "res://assets_src/thirdparty/environment/"
const RTS := DIR + "rts/"
const NAT := DIR + "nature/"

## path, целевая высота в world units (герой 1.8), макс. ширина/глубина.
const MODELS := {
	"house_a": {"path": RTS + "Houses_FirstAge_1_Level1.gltf", "height": 2.9, "span": 4.0},
	"house_b": {"path": RTS + "Houses_FirstAge_2_Level1.gltf", "height": 3.0, "span": 5.2},
	"house_c": {"path": RTS + "Houses_FirstAge_3_Level1.gltf", "height": 2.6, "span": 3.4},
	"town": {"path": RTS + "TownCenter_FirstAge_Level2.gltf", "height": 4.8, "span": 7.0},
	"tower": {"path": RTS + "WatchTower_FirstAge_Level1.gltf", "height": 4.3, "span": 3.0},
	"market": {"path": RTS + "Market_FirstAge_Level1.gltf", "height": 2.6, "span": 6.4},
	"windmill": {"path": RTS + "Windmill_FirstAge.gltf", "height": 5.8, "span": 5.4},
	"wall": {"path": RTS + "Wall_FirstAge.gltf", "height": 1.8, "span": 4.6},
	"barrel": {"path": RTS + "Barrel.gltf", "height": 1.0, "span": 1.0},
	"crate": {"path": RTS + "Crate.gltf", "height": 0.62, "span": 0.7},
	"crate_stack": {"path": RTS + "Crate_Stack1.gltf", "height": 1.0, "span": 0.9},
	"logs": {"path": RTS + "Logs.gltf", "height": 0.38, "span": 2.2},
	"rock_small": {"path": RTS + "Rock.gltf", "height": 0.55, "span": 1.0},
	"rock": {"path": RTS + "Resource_Rock_1.gltf", "height": 1.5, "span": 2.4},
	"rock_big": {"path": RTS + "Resource_Rock_2.gltf", "height": 2.4, "span": 4.0},
}

const TREES := {
	"birch_a": {"path": NAT + "BirchTree_1.gltf", "height": 7.2},
	"birch_b": {"path": NAT + "BirchTree_2.gltf", "height": 7.8},
	"birch_c": {"path": NAT + "BirchTree_3.gltf", "height": 6.4},
	"maple": {"path": NAT + "MapleTree_1.gltf", "height": 7.6},
	"dead_a": {"path": NAT + "DeadTree_1.gltf", "height": 6.6},
	"dead_b": {"path": NAT + "DeadTree_2.gltf", "height": 6.0},
	"bush_a": {"path": NAT + "Bush_Large.gltf", "height": 1.4},
	"bush_b": {"path": NAT + "Bush.gltf", "height": 1.0},
}

static var _merged_cache: Dictionary = {}
static var _tree_cache: Dictionary = {}
static var _mat_cache: Dictionary = {}
static var _prop_mat: ShaderMaterial = null


# --- ПУБЛИЧНОЕ API -----------------------------------------------------------

static func build_hub(parent: Node3D, region: String, gate_pos := Vector3(0.0, 0.0, -11.0)) -> Node3D:
	if parent == null or parent.has_node("AssetDecor"):
		return null
	var root := Node3D.new()
	root.name = "AssetDecor"
	parent.add_child(root)
	_apply_hide(root, "AssetDecor")
	if region == "camp":
		_camp_layout(root, gate_pos)
	else:
		_ruins_layout(root)
	return root


static func build_arena(parent: Node3D) -> Node3D:
	if parent == null or parent.has_node("AssetDecor"):
		return null
	var root := Node3D.new()
	root.name = "AssetDecor"
	parent.add_child(root)
	_apply_hide(root, "AssetDecor")
	# Поселение за северной стеной: читается поверх мерлонов и задаёт масштаб.
	_place(root, "tower", Vector3(-15.0, 0.0, -17.5), 0.10, "WatchTowerAsset")
	_place(root, "market", Vector3(15.5, 0.0, -18.0), -0.20, "MarketAsset")
	_place(root, "house_a", Vector3(-5.0, 0.0, -21.5), 4.70, "HouseAAsset")
	_place(root, "house_b", Vector3(5.5, 0.0, -23.0), 1.60, "HouseBAsset")
	_place(root, "town", Vector3(0.5, 0.0, -30.0), 0.02, "TownCenterAsset")
	_place(root, "windmill", Vector3(-25.5, 0.0, -27.0), 0.28, "WindmillAsset")
	# Обломки стены по флангам — вместо процедурных DistantRuins.
	_place(root, "wall", Vector3(-20.0, 0.0, -24.0), 0.22, "WallAssetL")
	_place(root, "wall", Vector3(20.0, 0.0, -25.0), -0.24, "WallAssetR")
	_place(root, "wall", Vector3(-24.0, 0.0, -15.0), 0.55, "WallAssetL2")

	_place_trees(root, [
		["birch_a", Vector3(-24.0, 0.0, -13.0), 0.4, 1.0],
		["birch_b", Vector3(23.5, 0.0, -12.0), 1.2, 1.05],
		["maple", Vector3(-28.0, 0.0, -20.0), 0.8, 1.0],
		["birch_c", Vector3(-22.5, 0.0, -21.0), 2.1, 0.95],
		["birch_a", Vector3(25.5, 0.0, -21.0), 0.2, 1.1],
		["maple", Vector3(23.0, 0.0, 12.5), 2.6, 0.95],
		["birch_b", Vector3(-24.5, 0.0, 12.0), 1.4, 1.0],
		["birch_c", Vector3(-27.0, 0.0, 3.0), 0.6, 1.0],
		["birch_a", Vector3(26.5, 0.0, 2.0), 1.8, 0.9],
		["dead_a", Vector3(-19.0, 0.0, -13.5), 0.5, 0.85],
		["dead_b", Vector3(19.5, 0.0, -14.0), 2.3, 0.8],
		["dead_a", Vector3(-21.0, 0.0, 9.0), 1.0, 0.75],
	])
	_place_bushes(root, [
		Vector3(-23.0, 0.0, -11.0), Vector3(22.5, 0.0, -10.0),
		Vector3(-25.0, 0.0, 11.0), Vector3(22.0, 0.0, 10.5),
	])
	_place_rocks(root, [
		["rock_small", Vector3(-18.6, 0.0, 9.2), 0.5, 1.0],
		["rock", Vector3(18.8, 0.0, 9.4), 2.4, 0.95],
		["rock_small", Vector3(-18.7, 0.0, -9.6), 1.3, 1.1],
		["rock", Vector3(18.9, 0.0, -9.2), 0.2, 0.8],
		["rock_big", Vector3(-26.0, 0.0, -5.0), 0.7, 0.9],
		["rock_big", Vector3(27.0, 0.0, -7.0), 2.0, 1.0],
		["rock", Vector3(-30.0, 0.0, -17.0), 1.1, 1.2],
		["rock_small", Vector3(29.0, 0.0, 7.0), 0.3, 1.0],
	])
	# Бочки/ящики/брёвна по углам — два merged-кластера (по 1 draw call).
	_place_cluster(root, "ArenaProps", [
		["barrel", Vector3(-17.5, 0.0, 7.9), 0.2],
		["barrel", Vector3(-16.8, 0.0, 7.1), 1.1],
		["crate", Vector3(-17.9, 0.0, 6.7), 0.5],
		["crate_stack", Vector3(-17.0, 0.0, 6.3), 0.9],
		["barrel", Vector3(17.6, 0.0, -7.4), 1.7],
		["crate", Vector3(16.9, 0.0, -8.1), 0.4],
		["logs", Vector3(-18.1, 0.0, -7.6), 1.2],
		["logs", Vector3(18.0, 0.0, 8.0), 0.5],
	])
	# Пропы у левой стены: попадают в стартовый кадр пролога.
	_place_cluster(root, "ArenaPropsNear", [
		["barrel", Vector3(-14.2, 0.0, 4.0), 0.4],
		["crate", Vector3(-13.4, 0.0, 3.2), 0.8],
		["crate_stack", Vector3(-13.8, 0.0, 4.7), 1.5],
		["logs", Vector3(-15.0, 0.0, 2.7), 1.0],
	])
	_place_cluster(root, "ArenaPropsMid", [
		["barrel", Vector3(-8.4, 0.0, -5.4), 1.3],
		["crate", Vector3(-7.6, 0.0, -5.9), 0.6],
		["logs", Vector3(-8.9, 0.0, -4.7), 0.2],
	])
	# Сухие деревья и камни внутри арены у стен — вместо процедурных валунов.
	_place_trees(root, [
		["dead_a", Vector3(-18.6, 0.0, 3.8), 0.4, 0.8],
		["dead_b", Vector3(18.8, 0.0, -5.6), 1.7, 0.75],
		["dead_a", Vector3(18.6, 0.0, 6.8), 2.4, 0.7],
	])
	_place_rocks(root, [
		["rock", Vector3(-19.0, 0.0, 3.1), 0.5, 0.95],
		["rock_small", Vector3(-18.7, 0.0, -5.8), 1.2, 1.0],
		["rock", Vector3(18.9, 0.0, 5.7), 2.1, 0.9],
		["rock_small", Vector3(18.8, 0.0, -3.4), 0.3, 1.1],
	])
	return root


# --- РАСКЛАДКИ ---------------------------------------------------------------

static func _camp_layout(root: Node3D, _gate_pos: Vector3) -> void:
	# Поселение по краям площадки: видно в кадре хаба, не перекрывает пилоны.
	# Поселение за костром: дома/башня/рынок читаются на фоне лагеря.
	_place(root, "tower", Vector3(-7.5, 0.0, -9.0), 0.34, "WatchTowerAsset")
	_place(root, "market", Vector3(7.0, 0.0, -8.6), -0.42, "MarketAsset")
	_place(root, "house_a", Vector3(-9.2, 0.0, -3.2), 4.62, "HouseAAsset")
	_place(root, "house_c", Vector3(9.0, 0.0, -3.0), 0.10, "HouseCAsset")
	_place(root, "windmill", Vector3(-15.0, 0.0, -12.0), 0.30, "WindmillAsset")

	_place_trees(root, [
		["birch_a", Vector3(-13.5, 0.0, 4.2), 0.4, 1.0],
		["birch_b", Vector3(-15.5, 0.0, -1.5), 1.9, 0.95],
		["maple", Vector3(-14.5, 0.0, -7.5), 0.7, 0.9],
		["birch_c", Vector3(13.5, 0.0, 4.8), 2.4, 0.9],
		["birch_a", Vector3(15.5, 0.0, -1.0), 1.2, 1.0],
		["birch_b", Vector3(14.5, 0.0, -7.0), 0.1, 0.95],
		["maple", Vector3(-18.0, 0.0, 9.0), 2.7, 0.85],
		["birch_c", Vector3(18.0, 0.0, 8.0), 1.6, 0.85],
		["birch_a", Vector3(-19.0, 0.0, -13.0), 0.3, 0.95],
		["birch_b", Vector3(19.5, 0.0, -13.5), 1.0, 0.9],
		["maple", Vector3(-21.0, 0.0, -4.0), 2.2, 1.0],
		["birch_c", Vector3(21.0, 0.0, -4.5), 0.5, 1.0],
		["dead_a", Vector3(-17.5, 0.0, 12.0), 1.3, 0.8],
		["dead_b", Vector3(18.0, 0.0, 12.5), 0.9, 0.75],
		["birch_a", Vector3(0.0, 0.0, -22.0), 0.0, 1.1],
		["birch_b", Vector3(-10.0, 0.0, -19.0), 2.0, 1.0],
		["birch_c", Vector3(10.5, 0.0, -19.5), 1.4, 1.0],
	])
	_place_bushes(root, [
		Vector3(-8.0, 0.0, 7.5), Vector3(8.0, 0.0, 8.0),
		Vector3(-14.5, 0.0, -3.5), Vector3(14.5, 0.0, -3.0),
		Vector3(2.5, 0.0, -10.5), Vector3(-2.5, 0.0, -11.0),
	])
	_place_rocks(root, [
		["rock_small", Vector3(-12.0, 0.0, 9.5), 0.3, 1.0],
		["rock", Vector3(12.5, 0.0, 9.8), 1.8, 0.95],
		["rock_small", Vector3(-13.5, 0.0, -9.5), 0.8, 1.1],
		["rock", Vector3(13.5, 0.0, -9.8), 2.2, 0.9],
		["rock_big", Vector3(-20.5, 0.0, 3.0), 0.4, 0.85],
		["rock_big", Vector3(20.5, 0.0, -12.0), 1.5, 1.0],
	])
	_place_cluster(root, "CampProps", [
		["barrel", Vector3(2.7, 0.0, -2.4), 0.3],
		["barrel", Vector3(3.5, 0.0, -1.5), 1.2],
		["barrel", Vector3(2.9, 0.0, -3.2), 2.1],
		["crate", Vector3(3.9, 0.0, -2.9), 0.7],
		["crate_stack", Vector3(4.4, 0.0, -1.8), 0.2],
		["logs", Vector3(-3.2, 0.0, -2.8), 1.1],
		["crate", Vector3(-4.0, 0.0, -2.6), 1.9],
		["barrel", Vector3(-6.4, 0.0, -2.4), 0.6],
		["crate", Vector3(-5.7, 0.0, -3.0), 1.4],
		["barrel", Vector3(6.3, 0.0, -1.9), 2.2],
		["crate", Vector3(5.7, 0.0, -2.6), 0.9],
	])


static func _ruins_layout(root: Node3D) -> void:
	_place(root, "tower", Vector3(18.0, 0.0, -17.5), -0.25, "WatchTowerAsset")
	_place(root, "wall", Vector3(-14.0, 0.0, -17.0), 0.20, "WallAssetL")
	_place(root, "wall", Vector3(14.0, 0.0, -18.0), -0.30, "WallAssetR")
	_place(root, "wall", Vector3(0.0, 0.0, -21.0), 0.05, "WallAssetC")
	_place_trees(root, [
		["dead_a", Vector3(-13.0, 0.0, 8.0), 0.4, 0.9],
		["dead_b", Vector3(14.5, 0.0, 7.0), 2.0, 0.85],
		["dead_a", Vector3(-17.0, 0.0, 0.0), 1.1, 0.8],
		["dead_b", Vector3(16.0, 0.0, -8.0), 0.2, 0.8],
		["dead_a", Vector3(0.0, 0.0, 14.0), 2.6, 0.75],
		["dead_b", Vector3(-22.0, 0.0, -13.0), 0.7, 0.9],
		["dead_a", Vector3(22.0, 0.0, -11.0), 1.4, 0.85],
	])
	_place_bushes(root, [Vector3(-16.5, 0.0, 8.8), Vector3(15.5, 0.0, 9.0)])
	_place_rocks(root, [
		["rock", Vector3(-17.5, 0.0, 7.5), 0.2, 1.0],
		["rock_small", Vector3(17.0, 0.0, 5.0), 1.5, 1.0],
		["rock_big", Vector3(-24.0, 0.0, -5.0), 2.4, 1.0],
		["rock", Vector3(24.0, 0.0, -6.0), 0.6, 0.9],
		["rock_big", Vector3(0.0, 0.0, -26.0), 1.0, 1.1],
	])


# --- УЗЛЫ СЦЕНЫ --------------------------------------------------------------

static func _place(parent: Node3D, id: String, pos: Vector3, yaw: float, node_name: String) -> MeshInstance3D:
	var def: Dictionary = MODELS.get(id, {})
	var mesh := _merged(String(def.get("path", "")))
	if mesh == null:
		return null
	var s := _fit_scale(mesh.get_aabb(), float(def.get("height", 1.0)), float(def.get("span", 0.0)))
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = _prop_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos + Vector3(0.0, -mesh.get_aabb().position.y * s + 0.01, 0.0)
	mi.rotation.y = yaw
	mi.scale = Vector3(s, s, s)
	parent.add_child(mi)
	return mi


static func _place_cluster(parent: Node3D, node_name: String, entries: Array) -> MeshInstance3D:
	var acc := {
		"v": PackedVector3Array(), "n": PackedVector3Array(),
		"c": PackedColorArray(), "i": PackedInt32Array(),
	}
	for e in entries:
		var def: Dictionary = MODELS.get(String(e[0]), {})
		var mesh := _merged(String(def.get("path", "")))
		if mesh == null:
			continue
		var aabb := mesh.get_aabb()
		var s := _fit_scale(aabb, float(def.get("height", 1.0)), float(def.get("span", 0.0)))
		var base: Vector3 = e[1]
		var xf := Transform3D(
			Basis(Vector3.UP, float(e[2])).scaled(Vector3(s, s, s)),
			base + Vector3(0.0, -aabb.position.y * s + 0.01, 0.0))
		_append_colored(mesh, xf, acc)
	if acc["v"].is_empty():
		return null
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(acc))
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = out
	mi.material_override = _prop_material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _place_trees(parent: Node3D, spots: Array) -> void:
	var groups: Dictionary = {}
	for s in spots:
		var kind := String(s[0])
		if not groups.has(kind):
			groups[kind] = []
		groups[kind].append(s)
	for kind in groups:
		var def: Dictionary = TREES.get(kind, {})
		var mesh := _tree_mesh(String(def.get("path", "")))
		if mesh == null:
			continue
		var aabb := mesh.get_aabb()
		var xforms: Array = []
		for s in groups[kind]:
			var h := float(def.get("height", 6.0)) * float(s[3])
			var sc := h / maxf(aabb.size.y, 0.001)
			var pos: Vector3 = s[1] + Vector3(0.0, -aabb.position.y * sc, 0.0)
			xforms.append(Transform3D(Basis(Vector3.UP, float(s[2])).scaled(Vector3(sc, sc, sc)), pos))
		_multi(parent, "Trees_" + kind, mesh, xforms)


static func _place_bushes(parent: Node3D, spots: Array) -> void:
	var mesh := _tree_mesh(String(TREES["bush_a"]["path"]))
	if mesh == null:
		return
	var aabb := mesh.get_aabb()
	var xforms: Array = []
	for i in spots.size():
		var sc := (1.35 + float(i % 2) * 0.2) / maxf(aabb.size.y, 0.001)
		var pos: Vector3 = spots[i] + Vector3(0.0, -aabb.position.y * sc, 0.0)
		xforms.append(Transform3D(Basis(Vector3.UP, float(i) * 1.7).scaled(Vector3(sc, sc, sc)), pos))
	_multi(parent, "Bushes", mesh, xforms)


static func _place_rocks(parent: Node3D, spots: Array) -> void:
	var groups: Dictionary = {}
	for s in spots:
		var kind := String(s[0])
		if not groups.has(kind):
			groups[kind] = []
		groups[kind].append(s)
	for kind in groups:
		var def: Dictionary = MODELS.get(kind, {})
		var mesh := _merged(String(def.get("path", "")))
		if mesh == null:
			continue
		var aabb := mesh.get_aabb()
		var xforms: Array = []
		for s in groups[kind]:
			var sc := _fit_scale(aabb, float(def.get("height", 1.0)) * float(s[3]), float(def.get("span", 0.0)))
			var pos: Vector3 = s[1] + Vector3(0.0, -aabb.position.y * sc, 0.0)
			xforms.append(Transform3D(Basis(Vector3.UP, float(s[2])).scaled(Vector3(sc, sc, sc)), pos))
		_multi(parent, "Rocks_" + kind, mesh, xforms)


static func _multi(parent: Node3D, node_name: String, mesh: Mesh, xforms: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var box := AABB()
	for i in xforms.size():
		var tb: AABB = _xform_aabb(mesh.get_aabb(), xforms[i])
		box = tb if i == 0 else box.merge(tb)
	node.custom_aabb = box
	_apply_hide(node, node_name)
	parent.add_child(node)
	return node


# --- МАТЕРИАЛЫ ---------------------------------------------------------------

static func _prop_material() -> ShaderMaterial:
	if _prop_mat == null:
		# 1 общий материал на все merged-модели: цвет уже в vertex COLOR.
		# doubled-sided: у glTF-паков Quaternius обмотка местами «вывернута».
		_prop_mat = Cel.material("paint", Color.WHITE, 0.30, 2.2, true, 3.0, 0.22, true, Vector2.ONE, true, true)
	return _prop_mat


static func _tree_material(path: String, mat_name: String) -> ShaderMaterial:
	var key := path + "|" + mat_name
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat: ShaderMaterial
	if mat_name.contains("Leaves"):
		var leaf := "bush_leaves.png"
		var tint := Color(0.44, 0.52, 0.40)
		if path.contains("Birch"):
			leaf = "birch_leaves.png"
			tint = Color(0.45, 0.54, 0.42)
		elif path.contains("Maple"):
			leaf = "maple_leaves.png"
			tint = Color(0.54, 0.43, 0.34)
		var tex := load(NAT + "textures/" + leaf) as Texture2D
		mat = Cel.textured(tex, tint, 0.92, false, 0.0, true, 0.35)
	else:
		var bark := "normal_bark.jpg"
		if path.contains("Birch"):
			bark = "birch_bark.jpg"
		elif path.contains("Maple"):
			bark = "maple_bark.jpg"
		var tex := load(NAT + "textures/" + bark) as Texture2D
		mat = Cel.textured(tex, Color(0.54, 0.47, 0.39), 0.88, false, 0.0, true)
	_mat_cache[key] = mat
	return mat


# --- ЗАГРУЗКА И СЛИЯНИЕ МЕШЕЙ ------------------------------------------------

static func _merged(path: String) -> ArrayMesh:
	if path == "":
		return null
	if _merged_cache.has(path):
		return _merged_cache[path]
	if not ResourceLoader.exists(path):
		push_warning("AssetDecor: missing " + path)
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate()
	var acc := {
		"v": PackedVector3Array(), "n": PackedVector3Array(),
		"c": PackedColorArray(), "i": PackedInt32Array(),
	}
	_collect(inst, Transform3D.IDENTITY, acc)
	inst.free()
	if acc["v"].is_empty():
		return null
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(acc))
	_merged_cache[path] = mesh
	return mesh


## Дерево оставляем двумя поверхностями (кора/листва), чтобы у каждой была
## своя albedo-текстура пака; MultiMesh батчит инстансы.
static func _tree_mesh(path: String) -> ArrayMesh:
	if path == "":
		return null
	if _tree_cache.has(path):
		return _tree_cache[path]
	if not ResourceLoader.exists(path):
		push_warning("AssetDecor: missing " + path)
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate()
	var found := _first_mesh(inst, Transform3D.IDENTITY)
	inst.free()
	if found.is_empty():
		return null
	var src: Mesh = found["mesh"]
	var xf: Transform3D = found["xf"]
	var out := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		_apply_transform(arrays, xf)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat: Material = src.surface_get_material(s)
		var mat_name := ""
		if mat != null:
			mat_name = mat.resource_name
		out.surface_set_material(s, _tree_material(path, mat_name))
	_tree_cache[path] = out
	return out


static func _collect(node: Node, xf: Transform3D, acc: Dictionary) -> void:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			_append_mesh(mi, t, acc)
	for child in node.get_children():
		_collect(child, t, acc)


static func _first_mesh(node: Node, xf: Transform3D) -> Dictionary:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return {"mesh": (node as MeshInstance3D).mesh, "xf": t}
	for child in node.get_children():
		var hit := _first_mesh(child, t)
		if not hit.is_empty():
			return hit
	return {}


static func _append_mesh(mi: MeshInstance3D, xf: Transform3D, acc: Dictionary) -> void:
	var mesh := mi.mesh
	for s in mesh.get_surface_count():
		var mat: Material = mesh.surface_get_material(s)
		if mat == null:
			mat = mi.get_surface_override_material(s)
		var col := _surface_color(mat)
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var base: int = acc["v"].size()
		var vs: PackedVector3Array = acc["v"]
		var ns: PackedVector3Array = acc["n"]
		var cs: PackedColorArray = acc["c"]
		var idx: PackedInt32Array = acc["i"]
		var nb := xf.basis.inverse().transposed()
		for v in verts:
			vs.append(xf * v)
			cs.append(col)
		var nrm = arrays[Mesh.ARRAY_NORMAL]
		if nrm == null:
			for i in verts.size():
				ns.append(Vector3.UP)
		else:
			var nn: PackedVector3Array = nrm
			if nn.size() != verts.size():
				for i in verts.size():
					ns.append(Vector3.UP)
			else:
				for n in nn:
					ns.append((nb * n).normalized())
		var src_idx = arrays[Mesh.ARRAY_INDEX]
		if src_idx == null:
			for i in verts.size():
				idx.append(base + i)
		else:
			var ii: PackedInt32Array = src_idx
			if ii.is_empty():
				for i in verts.size():
					idx.append(base + i)
			else:
				for i in ii:
					idx.append(base + i)
		acc["v"] = vs
		acc["n"] = ns
		acc["c"] = cs
		acc["i"] = idx


## Переносит уже готовый merged-меш (с COLOR) в общий аккумулятор.
static func _append_colored(mesh: Mesh, xf: Transform3D, acc: Dictionary) -> void:
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			continue
		var base: int = acc["v"].size()
		var vs: PackedVector3Array = acc["v"]
		var ns: PackedVector3Array = acc["n"]
		var cs: PackedColorArray = acc["c"]
		var idx: PackedInt32Array = acc["i"]
		var cols = arrays[Mesh.ARRAY_COLOR]
		var nb := xf.basis.inverse().transposed()
		for i in verts.size():
			vs.append(xf * verts[i])
			var c := Color(0.72, 0.70, 0.66)
			if cols != null:
				var cc: PackedColorArray = cols
				if cc.size() == verts.size():
					c = cc[i]
			cs.append(c)
		var nrm = arrays[Mesh.ARRAY_NORMAL]
		if nrm == null:
			for i in verts.size():
				ns.append(Vector3.UP)
		else:
			var nn: PackedVector3Array = nrm
			for n in nn:
				ns.append((nb * n).normalized())
		var src_idx = arrays[Mesh.ARRAY_INDEX]
		if src_idx == null:
			for i in verts.size():
				idx.append(base + i)
		else:
			var ii: PackedInt32Array = src_idx
			for i in ii:
				idx.append(base + i)
		acc["v"] = vs
		acc["n"] = ns
		acc["c"] = cs
		acc["i"] = idx


static func _arrays(acc: Dictionary) -> Array:
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = acc["v"]
	out[Mesh.ARRAY_NORMAL] = acc["n"]
	out[Mesh.ARRAY_COLOR] = acc["c"]
	out[Mesh.ARRAY_INDEX] = acc["i"]
	return out


static func _surface_color(mat: Material) -> Color:
	var c := Color(0.68, 0.66, 0.62)
	if mat is BaseMaterial3D:
		c = (mat as BaseMaterial3D).albedo_color
	elif mat is ShaderMaterial:
		var v = (mat as ShaderMaterial).get_shader_parameter("tint")
		if v is Color:
			c = v
	c.a = 1.0
	# Лёгкий подъём тёмного дерева: под cel-полосами иначе уходит в чёрный.
	return Color(pow(c.r, 0.85), pow(c.g, 0.85), pow(c.b, 0.85), 1.0)


static func _apply_transform(arrays: Array, xf: Transform3D) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		verts[i] = xf * verts[i]
	arrays[Mesh.ARRAY_VERTEX] = verts
	var nrm = arrays[Mesh.ARRAY_NORMAL]
	if nrm != null:
		var nb := xf.basis.inverse().transposed()
		var ns: PackedVector3Array = nrm
		for i in ns.size():
			ns[i] = (nb * ns[i]).normalized()
		arrays[Mesh.ARRAY_NORMAL] = ns


static func _fit_scale(aabb: AABB, height: float, span: float) -> float:
	var s := height / maxf(aabb.size.y, 0.001)
	if span > 0.0:
		var footprint := maxf(aabb.size.x, aabb.size.z)
		if footprint > 0.001:
			s = minf(s, span / footprint)
	return s


static func _xform_aabb(aabb: AABB, xf: Transform3D) -> AABB:
	var out := AABB(xf * aabb.get_endpoint(0), Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xf * aabb.get_endpoint(i))
	return out


static func _apply_hide(node: Node3D, node_name: String) -> void:
	if OS.get_environment("QA_HIDE_ALL") == "1" or node_name in OS.get_environment("QA_HIDE").split(","):
		node.visible = false
