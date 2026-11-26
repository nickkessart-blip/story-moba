class_name UnitSilhouette
extends RefCounted
## Процедурные силуэты из примитивов. В GL Compatibility нет инстансинга,
## поэтому статичные части мержатся в один ArrayMesh с вершинными цветами:
## 1 поверхность = 1 draw call. Отдельными узлами остаются только
## анимируемые пивоты: тело (дыхание), плащ, оружие, руки/ноги босса.

static var _mesh_cache: Dictionary = {}
static var _tint_mats: Dictionary = {}
static var _glow_mats: Dictionary = {}
static var _abs_mat: Material
static var _unshaded_mat: StandardMaterial3D
static var _hero_cache: Dictionary = {}
static var _boss_cache: Dictionary = {}
static var _creep_cache: Dictionary = {}
static var _tower_cache: Dictionary = {}

const DARK := Color(0.055, 0.06, 0.08)
const GOLD := Color(0.96, 0.8, 0.34)
const STEEL := Color(0.78, 0.82, 0.88)
# Каменный колосс: тёмные суставы, мох (вершинные lowlights), холодные руны.
const JOINT := Color(0.17, 0.19, 0.22)
const MOSS := Color(0.28, 0.42, 0.24)
const MOSS_LIGHT := Color(0.37, 0.52, 0.29)
const GLOW_CYAN := Color(0.56, 0.92, 1.0)
const GLOW_CORE := Color(0.82, 0.98, 1.0)


# ---------------------------------------------------------------- кэш мешей

static func _box(size: Vector3) -> BoxMesh:
	var key := "box:%.3f:%.3f:%.3f" % [size.x, size.y, size.z]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := BoxMesh.new()
	m.size = size
	_mesh_cache[key] = m
	return m


static func _cyl(top_radius: float, bottom_radius: float, height: float, segments := 8) -> CylinderMesh:
	var key := "cyl:%.3f:%.3f:%.3f:%d" % [top_radius, bottom_radius, height, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = top_radius
	m.bottom_radius = bottom_radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	_mesh_cache[key] = m
	return m


static func _sphere(radius: float, segments := 8) -> SphereMesh:
	var key := "sph:%.3f:%d" % [radius, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segments
	m.rings = maxi(3, int(segments / 2))
	_mesh_cache[key] = m
	return m


static func _cone(radius: float, height: float, segments := 8) -> CylinderMesh:
	var key := "cone:%.3f:%.3f:%d" % [radius, height, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = 0.0
	m.bottom_radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	_mesh_cache[key] = m
	return m


# ---------------------------------------------------------------- материалы

## Материал тела: handpainted текстура + вершинные цвета как относительные тени.
## Один материал на цвет скина, создаётся только при смене скина.
static func tint_material(color: Color, per_vertex := false) -> Material:
	var key := color.to_html()
	if per_vertex:
		key += ":v"
	if _tint_mats.has(key):
		return _tint_mats[key]
	var m := Cel.material("paint", color, 0.35, 0.6, true, 3.0, 0.20)
	_tint_mats[key] = m
	return m


## Абсолютные цвета (оружие, металл) с toon-освещением.
static func _abs_material() -> Material:
	if _abs_mat != null:
		return _abs_mat
	_abs_mat = Cel.material("paint", Color.WHITE, 0.5, 0.8, true, 3.0, 0.24)
	return _abs_mat


## Камень колосса: крупные плиты текстуры, плотные 3 полосы, усиленный rim.
static func _stone_material(color: Color) -> Material:
	# Текстура камня в среднем ~0.33, поэтому тинт поднимаем: иначе колосс уходит в чёрный.
	var tint := Color(color.r * 1.95, color.g * 1.95, color.b * 1.85)
	return Cel.material("stone", tint, 0.92, 0.4, true, 3.0, 0.3)


## Каменные пластины обычного босса — приглушённый серый с оттенком скина.
static func _stone_plate_material(color: Color) -> Material:
	var tint := color.lerp(Color(0.58, 0.57, 0.56), 0.65)
	tint = Color(tint.r * 1.55, tint.g * 1.55, tint.b * 1.5)
	return Cel.material("stone", tint, 0.9, 0.55, true, 3.0, 0.26)


## Unshaded абсолютные цвета: глаза, кристаллы, «эмиссивные» сферы.
## Glow в Compatibility не используем — только яркий unshaded.
static func _unshaded_material() -> StandardMaterial3D:
	if _unshaded_mat != null:
		return _unshaded_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.roughness = 1.0
	_unshaded_mat = m
	return m


## Unshaded с цветом материала (белый вершинный цвет кристалла/кольца башни).
static func glow_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _glow_mats.has(key):
		return _glow_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.roughness = 1.0
	_glow_mats[key] = m
	return m


# ---------------------------------------------------------------- батчи

## Батч: [PackedVector3Array, PackedVector3Array, PackedColorArray, PackedInt32Array].
static func _batch() -> Array:
	var b: Array = []
	b.resize(4)
	b[0] = PackedVector3Array()
	b[1] = PackedVector3Array()
	b[2] = PackedColorArray()
	b[3] = PackedInt32Array()
	return b


static func _tf(pos: Vector3, rot := Vector3.ZERO, scale := Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot)
	b.x *= scale.x
	b.y *= scale.y
	b.z *= scale.z
	return Transform3D(b, pos)


static func _add_mesh(batch: Array, mesh: Mesh, xform: Transform3D, color: Color) -> void:
	if mesh == null:
		return
	var arrays := mesh.surface_get_arrays(0)
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if src_v.is_empty():
		return
	var src_n = arrays[Mesh.ARRAY_NORMAL]
	var src_i = arrays[Mesh.ARRAY_INDEX]
	var verts: PackedVector3Array = batch[0]
	var normals: PackedVector3Array = batch[1]
	var colors: PackedColorArray = batch[2]
	var indices: PackedInt32Array = batch[3]
	var base := verts.size()
	var nb := xform.basis.inverse().transposed()
	var has_normals: bool = src_n != null and src_n.size() == src_v.size()
	for i in src_v.size():
		verts.append(xform * src_v[i])
		if has_normals:
			normals.append((nb * src_n[i]).normalized())
		else:
			normals.append(Vector3.UP)
		colors.append(color)
	if src_i == null or src_i.is_empty():
		for i in src_v.size():
			indices.append(base + i)
	else:
		for i in src_i.size():
			indices.append(base + int(src_i[i]))
	batch[0] = verts
	batch[1] = normals
	batch[2] = colors
	batch[3] = indices


static func _b_box(batch: Array, size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	_add_mesh(batch, _box(size), _tf(pos, rot), color)


static func _b_cyl(batch: Array, top: float, bottom: float, height: float, pos: Vector3, color: Color, rot := Vector3.ZERO, segments := 8) -> void:
	_add_mesh(batch, _cyl(top, bottom, height, segments), _tf(pos, rot), color)


static func _b_sphere(batch: Array, radius: float, pos: Vector3, color: Color, segments := 8) -> void:
	_add_mesh(batch, _sphere(radius, segments), _tf(pos), color)


static func _b_cone(batch: Array, radius: float, height: float, pos: Vector3, color: Color, rot := Vector3.ZERO, segments := 8) -> void:
	_add_mesh(batch, _cone(radius, height, segments), _tf(pos, rot), color)


static func _b_seg(batch: Array, a: Vector3, b: Vector3, thickness: float, color: Color) -> void:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return
	var basis := Basis(Quaternion(Vector3.UP, d.normalized()))
	_add_mesh(batch, _box(Vector3(thickness, length, thickness)), Transform3D(basis, (a + b) * 0.5), color)


static func _b_torus(batch: Array, radius: float, pos: Vector3, color: Color, scale := Vector3.ONE) -> void:
	_add_mesh(batch, Fx.torus_mesh(radius), _tf(pos, Vector3.ZERO, scale), color)


static func _commit(batch: Array) -> ArrayMesh:
	var verts: PackedVector3Array = batch[0]
	if verts.is_empty():
		return null
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = batch[1]
	arrays[Mesh.ARRAY_COLOR] = batch[2]
	arrays[Mesh.ARRAY_INDEX] = batch[3]
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func _pivot(parent: Node3D, node_name: String, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


static func _mesh_node(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, material: Material, cast := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	mi.material_override = material
	mi.set_meta("keep_mat", true)
	if not cast:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _shade(t: float) -> Color:
	var v := clampf(t, 0.0, 1.0)
	return Color(v, v, v)


# ---------------------------------------------------------------- герои

static func build_hero(visual_root: Node3D, base_color: Color, hero_id: String) -> Node3D:
	if visual_root == null:
		return null
	var meshes := _hero_meshes(hero_id)
	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)

	var body_pivot := _pivot(root, "BodyPivot", Vector3(0.0, 0.85, 0.0))
	if meshes.has("body"):
		_mesh_node(body_pivot, "Body", meshes["body"], Vector3(0.0, -0.85, 0.0), tint_material(base_color))
	if meshes.has("glow"):
		_mesh_node(body_pivot, "Glow", meshes["glow"], Vector3(0.0, -0.85, 0.0), _unshaded_material(), false)

	var cloak_pivot := _pivot(root, "CloakPivot", Vector3(0.0, 1.32, -0.23))
	if meshes.has("cloak"):
		_mesh_node(cloak_pivot, "CloakMesh", meshes["cloak"], Vector3.ZERO, tint_material(base_color))

	if meshes.has("weapon_r"):
		var wr := _pivot(body_pivot, "WeaponR", Vector3(0.4, 0.05, 0.02))
		_mesh_node(wr, "WeaponRMesh", meshes["weapon_r"], Vector3.ZERO, _abs_material(), false)
		if meshes.has("weapon_r_glow"):
			_mesh_node(wr, "WeaponRGlow", meshes["weapon_r_glow"], Vector3.ZERO, _unshaded_material(), false)
	if meshes.has("weapon_l"):
		var wl := _pivot(body_pivot, "WeaponL", Vector3(-0.4, 0.05, 0.02))
		_mesh_node(wl, "WeaponLMesh", meshes["weapon_l"], Vector3.ZERO, _abs_material(), false)
	return root


## Смена скина: геометрию не пересобираем, меняем только материал тела/плаща.
static func apply_skin(visual_root: Node3D, color: Color) -> void:
	if visual_root == null:
		return
	var mat := tint_material(color)
	var body := visual_root.find_child("Body", true, false)
	if body is MeshInstance3D:
		body.material_override = mat
	var cloak := visual_root.find_child("CloakMesh", true, false)
	if cloak is MeshInstance3D:
		cloak.material_override = mat


static func _hero_meshes(hero_id: String) -> Dictionary:
	if _hero_cache.has(hero_id):
		return _hero_cache[hero_id]
	var body := _batch()
	var cloak := _batch()
	var wr := _batch()
	var wr_glow := _batch()
	var wl := _batch()
	var glow := _batch()

	_hero_common(body, glow)
	match hero_id:
		"atlas":
			_build_atlas(body, wr, glow)
		"kenta":
			_build_kenta(body, cloak, wl, wr)
		"rin":
			_build_rin(body, cloak, wl)
		"mira":
			_build_mira(body, cloak, wr, wr_glow, glow)
		"grom":
			_build_grom(body, wr)
		"ten":
			_build_ten(body, cloak, wl, wr, glow)
		_:
			_build_atlas(body, wr, glow)

	var out := {}
	var bm := _commit(body)
	if bm != null:
		out["body"] = bm
	var cm := _commit(cloak)
	if cm != null:
		out["cloak"] = cm
	var rm := _commit(wr)
	if rm != null:
		out["weapon_r"] = rm
	var rgm := _commit(wr_glow)
	if rgm != null:
		out["weapon_r_glow"] = rgm
	var lm := _commit(wl)
	if lm != null:
		out["weapon_l"] = lm
	var gm := _commit(glow)
	if gm != null:
		out["glow"] = gm
	_hero_cache[hero_id] = out
	return out


static func _hero_common(body: Array, glow: Array) -> void:
	# Ноги и ступни.
	for side in [-1.0, 1.0]:
		var x: float = 0.15 * float(side)
		_b_box(body, Vector3(0.16, 0.44, 0.18), Vector3(x, 0.3, 0.0), _shade(0.58))
		_b_box(body, Vector3(0.19, 0.11, 0.27), Vector3(x, 0.055, 0.05), _shade(0.42))

	# Бёдра, торс, пояс.
	_b_box(body, Vector3(0.46, 0.28, 0.4), Vector3(0.0, 0.76, 0.0), _shade(0.5))
	_b_box(body, Vector3(0.52, 0.58, 0.38), Vector3(0.0, 1.14, 0.0), _shade(0.92))
	_b_box(body, Vector3(0.56, 0.12, 0.46), Vector3(0.0, 0.85, 0.0), _shade(0.38))
	_b_box(body, Vector3(0.54, 0.38, 0.46), Vector3(0.0, 1.13, 0.0), _shade(0.7))

	# Плечи/руки. Клинки и молоты крепятся к пивотам у кистей.
	for side in [-1.0, 1.0]:
		var x: float = 0.4 * float(side)
		_b_box(body, Vector3(0.14, 0.44, 0.15), Vector3(x, 1.09, 0.0), _shade(0.66))
		_b_box(body, Vector3(0.15, 0.13, 0.16), Vector3(x, 0.88, 0.02), _shade(0.72))
		_b_box(body, Vector3(0.26, 0.14, 0.3), Vector3(0.42 * side, 1.31, 0.0), _shade(0.54))

	# Шея и голова.
	_b_cyl(body, 0.11, 0.12, 0.16, Vector3(0.0, 1.4, 0.0), _shade(0.7), Vector3.ZERO, 7)
	_b_sphere(body, 0.26, Vector3(0.0, 1.52, 0.0), _shade(1.0), 10)

	# Глаза: тёмные unshaded, у Тени перекрываются яркими.
	for side in [-1.0, 1.0]:
		_b_sphere(glow, 0.03, Vector3(0.088 * side, 1.53, 0.263), DARK, 6)


static func _build_atlas(body: Array, wr: Array, glow: Array) -> void:
	# Тяжёлые наплечники, шлем с визором, щит и молот.
	for side in [-1.0, 1.0]:
		var x: float = 0.44 * float(side)
		_b_box(body, Vector3(0.36, 0.24, 0.42), Vector3(x, 1.31, 0.0), _shade(0.52))
		_b_box(body, Vector3(0.38, 0.06, 0.44), Vector3(x, 1.43, 0.0), GOLD)
	_b_box(body, Vector3(0.38, 0.28, 0.4), Vector3(0.0, 1.68, 0.0), _shade(0.72))
	_b_box(body, Vector3(0.09, 0.18, 0.42), Vector3(0.0, 1.82, -0.01), GOLD)
	_b_box(glow, Vector3(0.31, 0.07, 0.035), Vector3(0.0, 1.65, 0.23), Color(0.72, 0.88, 1.0))

	# Щит в левой руке — часть тела, поэтому не тратит draw call.
	_b_box(body, Vector3(0.54, 0.66, 0.1), Vector3(-0.56, 0.95, 0.14), _shade(0.72), Vector3(0.0, 0.0, 0.06))
	_b_box(body, Vector3(0.6, 0.72, 0.055), Vector3(-0.56, 0.95, 0.085), _shade(0.35), Vector3(0.0, 0.0, 0.06))
	_b_sphere(body, 0.1, Vector3(-0.55, 0.95, 0.2), GOLD, 8)

	# Молот: рукоять, боёк, золотая лента.
	_b_cyl(wr, 0.038, 0.048, 0.86, Vector3(0.0, -0.18, 0.0), Color(0.32, 0.23, 0.16), Vector3.ZERO, 6)
	_b_box(wr, Vector3(0.36, 0.25, 0.23), Vector3(0.0, -0.65, 0.0), Color(0.62, 0.67, 0.74))
	_b_box(wr, Vector3(0.38, 0.07, 0.25), Vector3(0.0, -0.65, 0.0), GOLD)


static func _build_kenta(body: Array, cloak: Array, wl: Array, wr: Array) -> void:
	# Капюшон, тёмный плащ, два коротких клинка.
	_b_cone(body, 0.33, 0.52, Vector3(0.0, 1.68, -0.12), _shade(0.4), Vector3(0.08, 0.0, 0.0))
	_b_box(body, Vector3(0.3, 0.13, 0.045), Vector3(0.0, 1.48, 0.225), _shade(0.22))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.25, 0.15, 0.34), Vector3(0.41 * side, 1.3, 0.0), _shade(0.48))

	_b_box(cloak, Vector3(0.58, 0.94, 0.07), Vector3(0.0, -0.45, 0.0), _shade(0.3))
	_b_box(cloak, Vector3(0.44, 0.8, 0.05), Vector3(0.0, -0.41, 0.046), _shade(0.44))

	_weapon_blade(wl, 1.35, 0.4)
	_weapon_blade(wr, 1.35, 0.4)


static func _build_rin(body: Array, cloak: Array, wl: Array) -> void:
	# Лук, колчан, лёгкий плащ и перья.
	_b_box(cloak, Vector3(0.56, 0.84, 0.06), Vector3(0.0, -0.41, 0.0), _shade(1.0))
	_b_box(cloak, Vector3(0.58, 0.09, 0.065), Vector3(0.0, -0.03, 0.0), _shade(0.8))

	# Колчан и две стрелы на спине.
	_b_cyl(body, 0.1, 0.12, 0.46, Vector3(0.2, 1.12, -0.29), _shade(0.42), Vector3(-0.3, 0.0, 0.3), 7)
	for i in 2:
		var ox := 0.19 + float(i) * 0.04
		_b_cyl(body, 0.014, 0.014, 0.5, Vector3(ox, 1.34, -0.28), Color(0.8, 0.76, 0.62), Vector3(-0.28, 0.0, 0.21 + float(i) * 0.09), 5)
		_b_box(body, Vector3(0.06, 0.1, 0.025), Vector3(ox - 0.02, 1.57, -0.33), Color(0.92, 0.72, 0.4), Vector3(-0.28, 0.0, 0.21 + float(i) * 0.09))
	for i in 2:
		_b_cone(body, 0.045, 0.28, Vector3(0.16 + float(i) * 0.06, 1.81, -0.06), Color(0.94, 0.86, 0.58), Vector3(0.32, 0.0, -0.25 - float(i) * 0.14), 6)

	# Лук в левой руке: дуга из четырёх сегментов + тетива.
	_b_cyl(wl, 0.028, 0.028, 0.24, Vector3(0.0, 0.0, 0.15), _shade(0.52), Vector3.ZERO, 6)
	_b_seg(wl, Vector3(0.0, 0.1, 0.15), Vector3(0.0, 0.42, 0.23), 0.036, Color(0.62, 0.55, 0.34))
	_b_seg(wl, Vector3(0.0, 0.42, 0.23), Vector3(0.0, 0.62, 0.13), 0.031, Color(0.7, 0.62, 0.38))
	_b_seg(wl, Vector3(0.0, -0.1, 0.15), Vector3(0.0, -0.42, 0.23), 0.036, Color(0.62, 0.55, 0.34))
	_b_seg(wl, Vector3(0.0, -0.42, 0.23), Vector3(0.0, -0.62, 0.13), 0.031, Color(0.7, 0.62, 0.38))
	_b_seg(wl, Vector3(0.0, 0.62, 0.13), Vector3(0.0, -0.62, 0.13), 0.012, DARK)


static func _build_mira(body: Array, cloak: Array, wr: Array, wr_glow: Array, glow: Array) -> void:
	# Посох с яркой сферой, светлый плащ, ободок.
	_b_box(cloak, Vector3(0.6, 1.0, 0.06), Vector3(0.0, -0.49, 0.0), _shade(1.0))
	_b_box(cloak, Vector3(0.62, 0.09, 0.065), Vector3(0.0, -0.045, 0.0), GOLD)
	_b_cyl(body, 0.36, 0.48, 0.54, Vector3(0.0, 0.63, 0.0), _shade(0.98), Vector3.ZERO, 9)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.27, 0.17, 0.35), Vector3(0.41 * side, 1.3, 0.0), _shade(1.0))
	_b_torus(glow, 0.215, Vector3(0.0, 1.76, 0.0), Color(1.0, 0.9, 0.55), Vector3(1.0, 0.5, 1.0))

	# Посох: древко и тёмная обмотка. Сфера и кольцо — в отдельном пивоте оружия.
	_b_cyl(wr, 0.038, 0.048, 1.54, Vector3(0.0, 0.2, 0.02), Color(0.42, 0.32, 0.24), Vector3.ZERO, 7)
	_b_cyl(wr, 0.05, 0.05, 0.18, Vector3(0.0, 0.55, 0.02), Color(0.7, 0.58, 0.32), Vector3.ZERO, 6)
	# Сфера и кольцо крепятся к пивоту оружия и двигаются вместе с посохом.
	_b_sphere(wr_glow, 0.13, Vector3(0.0, 0.99, 0.02), Color(0.62, 1.0, 0.82), 10)
	_b_torus(wr_glow, 0.2, Vector3(0.0, 0.99, 0.02), Color(0.5, 0.95, 0.75), Vector3(1.0, 0.8, 1.0))


static func _build_grom(body: Array, wr: Array) -> void:
	# Рогатый шлем, широкие плечи, тяжёлый топор.
	for side in [-1.0, 1.0]:
		var x: float = 0.46 * float(side)
		_b_box(body, Vector3(0.44, 0.26, 0.46), Vector3(x, 1.32, 0.0), _shade(0.48))
		_b_box(body, Vector3(0.46, 0.065, 0.48), Vector3(x, 1.45, 0.0), _shade(0.9))
	_b_box(body, Vector3(0.4, 0.29, 0.42), Vector3(0.0, 1.67, 0.0), _shade(0.56))
	_b_cone(body, 0.08, 0.38, Vector3(-0.25, 1.82, 0.0), Color(0.92, 0.87, 0.72), Vector3(0.0, 0.0, 0.62), 7)
	_b_cone(body, 0.08, 0.38, Vector3(0.25, 1.82, 0.0), Color(0.92, 0.87, 0.72), Vector3(0.0, 0.0, -0.62), 7)

	_b_cyl(wr, 0.052, 0.062, 1.04, Vector3(0.0, -0.22, 0.0), Color(0.3, 0.21, 0.14), Vector3.ZERO, 7)
	_b_box(wr, Vector3(0.48, 0.44, 0.075), Vector3(0.0, -0.73, 0.0), Color(0.58, 0.62, 0.68))
	_b_box(wr, Vector3(0.52, 0.46, 0.028), Vector3(0.0, -0.73, 0.046), STEEL)
	_b_box(wr, Vector3(0.1, 0.17, 0.1), Vector3(0.0, -0.96, 0.0), Color(0.38, 0.34, 0.3))


static func _build_ten(body: Array, cloak: Array, wl: Array, wr: Array, glow: Array) -> void:
	# Двойные кинжалы, длинный плащ, яркие глаза.
	_b_cone(body, 0.34, 0.54, Vector3(0.0, 1.69, -0.14), _shade(0.32), Vector3(0.05, 0.0, 0.0))
	_b_box(body, Vector3(0.29, 0.17, 0.045), Vector3(0.0, 1.46, 0.225), _shade(0.2))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.29, 0.17, 0.37), Vector3(0.42 * side, 1.3, 0.0), _shade(0.38))
	# Перекрываем тёмные глаза яркими (чуть впереди маски/капюшона).
	for side in [-1.0, 1.0]:
		_b_sphere(glow, 0.04, Vector3(0.088 * side, 1.53, 0.27), Color(0.58, 0.74, 1.0), 6)

	_b_box(cloak, Vector3(0.62, 1.14, 0.06), Vector3(0.0, -0.55, 0.0), _shade(0.25))
	_b_box(cloak, Vector3(0.46, 0.94, 0.05), Vector3(0.0, -0.47, 0.045), _shade(0.36))

	_weapon_blade(wl, 1.28, 0.46)
	_weapon_blade(wr, 1.28, 0.46)


static func _weapon_blade(batch: Array, tint: float, length: float) -> void:
	_b_cyl(batch, 0.028, 0.032, 0.18, Vector3(0.0, -0.07, 0.0), Color(0.24, 0.2, 0.18), Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.16, 0.035, 0.06), Vector3(0.0, -0.17, 0.0), Color(0.72, 0.62, 0.34))
	_b_box(batch, Vector3(0.058, length, 0.02), Vector3(0.0, -0.2 - length * 0.5, 0.012), Color(0.72 * tint, 0.76 * tint, 0.82 * tint))


# ---------------------------------------------------------------- крипы

static func build_minion(visual_root: Node3D, base_color: Color, tier: float) -> Node3D:
	if visual_root == null:
		return null
	var key := "minion_elite" if tier >= 3.5 else "minion"
	if not _creep_cache.has(key):
		var body := _batch()
		# Ноги.
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.11, 0.2, 0.13), Vector3(0.12 * side, 0.12, 0.0), _shade(0.5))
		# Корпус и голова.
		_b_box(body, Vector3(0.5, 0.62, 0.5), Vector3(0.0, 0.36, 0.0), _shade(0.95))
		_b_box(body, Vector3(0.54, 0.16, 0.52), Vector3(0.0, 0.28, 0.0), _shade(0.45))
		_b_sphere(body, 0.19, Vector3(0.0, 0.79, 0.0), _shade(1.0), 9)
		# Руки и коготь.
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.08, 0.28, 0.09), Vector3(0.29 * side, 0.48, 0.0), _shade(0.72))
		_b_cyl(body, 0.022, 0.026, 0.14, Vector3(0.32, 0.32, 0.03), Color(0.24, 0.2, 0.18), Vector3.ZERO, 5)
		_b_box(body, Vector3(0.045, 0.3, 0.018), Vector3(0.33, 0.14, 0.045), Color(0.72, 0.76, 0.82))
		# Глаза тёмные, читаются точками.
		for side in [-1.0, 1.0]:
			_b_sphere(body, 0.028, Vector3(0.06 * side, 0.8, 0.195), DARK, 6)
		if key == "minion_elite":
			for side in [-1.0, 1.0]:
				_b_box(body, Vector3(0.2, 0.13, 0.27), Vector3(0.31 * side, 0.61, 0.0), _shade(0.4))
				_b_cone(body, 0.05, 0.24, Vector3(0.11 * side, 0.94, 0.0), _shade(1.0), Vector3(0.0, 0.0, 0.35 * side), 6)
		_creep_cache[key] = _commit(body)

	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	var pivot := _pivot(root, "BodyPivot", Vector3(0.0, 0.45, 0.0))
	_mesh_node(pivot, "Body", _creep_cache[key], Vector3(0.0, -0.45, 0.0), tint_material(base_color, true))
	return root


static func build_dummy(visual_root: Node3D, base_color: Color) -> Node3D:
	if visual_root == null:
		return null
	if not _creep_cache.has("dummy"):
		var body := _batch()
		_b_box(body, Vector3(0.1, 1.1, 0.1), Vector3(0.0, 0.5, -0.16), _shade(0.42))
		_b_box(body, Vector3(0.9, 0.1, 0.1), Vector3(0.0, 1.03, -0.16), _shade(0.55))
		_b_box(body, Vector3(0.52, 0.54, 0.36), Vector3(0.0, 0.63, 0.0), _shade(1.0))
		_b_box(body, Vector3(0.56, 0.09, 0.4), Vector3(0.0, 0.5, 0.0), _shade(0.7))
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.1, 0.42, 0.1), Vector3(0.33 * side, 0.72, -0.05), _shade(1.0))
		_b_torus(body, 0.17, Vector3(0.0, 0.68, 0.19), Color(0.72, 0.2, 0.18))
		_creep_cache["dummy"] = _commit(body)
	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	var pivot := _pivot(root, "BodyPivot", Vector3(0.0, 0.55, 0.0))
	_mesh_node(pivot, "Body", _creep_cache["dummy"], Vector3(0.0, -0.55, 0.0), tint_material(base_color, true))
	return root


static func build_escort(visual_root: Node3D, base_color: Color) -> Node3D:
	if visual_root == null:
		return null
	if not _creep_cache.has("escort"):
		var body := _batch()
		_b_box(body, Vector3(0.5, 0.6, 0.5), Vector3(0.0, 0.36, 0.0), _shade(1.0))
		_b_box(body, Vector3(0.54, 0.14, 0.52), Vector3(0.0, 0.28, 0.0), _shade(0.55))
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.1, 0.36, 0.38), Vector3(0.32 * side, 0.5, 0.0), _shade(0.68))
		_creep_cache["escort"] = _commit(body)
	if not _creep_cache.has("escort_glow"):
		var glow := _batch()
		_b_sphere(glow, 0.16, Vector3(0.0, 1.12, 0.0), Color(1.0, 0.86, 0.42), 10)
		_b_torus(glow, 0.24, Vector3(0.0, 1.12, 0.0), Color(1.0, 0.74, 0.28), Vector3(1.0, 0.7, 1.0))
		_creep_cache["escort_glow"] = _commit(glow)
	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	var pivot := _pivot(root, "BodyPivot", Vector3(0.0, 0.45, 0.0))
	_mesh_node(pivot, "Body", _creep_cache["escort"], Vector3(0.0, -0.45, 0.0), tint_material(base_color, true))
	_mesh_node(pivot, "Glow", _creep_cache["escort_glow"], Vector3(0.0, -0.45, 0.0), _unshaded_material(), false)
	return root


# ---------------------------------------------------------------- боссы

## kind: "boss" | "oracle" | "colossus".
static func build_boss(visual_root: Node3D, base_color: Color, kind: String) -> Node3D:
	if visual_root == null:
		return null
	var meshes := _boss_meshes(kind)
	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)

	# Колосс каменный: один stone-материал на тело и конечности.
	# Остальные боссы остаются в paint-стиле; у «boss» — пара каменных пластин.
	var is_stone := kind == "colossus"
	var body_mat: Material = _stone_material(base_color) if is_stone else tint_material(base_color)
	var plate_mat: Material = _stone_plate_material(base_color) if kind == "boss" else body_mat
	var body_y: float = meshes.get("body_y", 1.2)

	var body_pivot := _pivot(root, "BodyPivot", Vector3(0.0, body_y, 0.0))
	if meshes.has("body"):
		_mesh_node(body_pivot, "Body", meshes["body"], Vector3(0.0, -body_y, 0.0), body_mat)
	if meshes.has("stone"):
		_mesh_node(body_pivot, "BodyStone", meshes["stone"], Vector3(0.0, -body_y, 0.0), plate_mat)
	if meshes.has("glow"):
		_mesh_node(body_pivot, "Glow", meshes["glow"], Vector3(0.0, -body_y, 0.0), _unshaded_material(), false)

	if meshes.has("arm_l"):
		var al := _pivot(root, "ArmL", meshes.get("arm_pos_l", Vector3(-0.82, 1.78, 0.05)))
		if is_stone:
			al.rotation.z = -0.07
		_mesh_node(al, "ArmLMesh", meshes["arm_l"], Vector3.ZERO, body_mat)
	if meshes.has("arm_r") or meshes.has("arm_r_glow"):
		var ar := _pivot(root, "ArmR", meshes.get("arm_pos_r", Vector3(0.82, 1.78, 0.05)))
		if is_stone:
			ar.rotation.z = 0.07
		if meshes.has("arm_r"):
			_mesh_node(ar, "ArmRMesh", meshes["arm_r"], Vector3.ZERO, body_mat)
		if meshes.has("arm_r_glow"):
			_mesh_node(ar, "ArmRGlow", meshes["arm_r_glow"], Vector3.ZERO, _unshaded_material(), false)
	if meshes.has("leg_l"):
		var ll := _pivot(root, "LegL", meshes.get("leg_pos_l", Vector3(-0.5, 1.0, 0.02)))
		if is_stone:
			ll.rotation.z = -0.04
		_mesh_node(ll, "LegLMesh", meshes["leg_l"], Vector3.ZERO, body_mat)
	if meshes.has("leg_r"):
		var lr := _pivot(root, "LegR", meshes.get("leg_pos_r", Vector3(0.5, 1.0, 0.02)))
		if is_stone:
			lr.rotation.z = 0.04
		_mesh_node(lr, "LegRMesh", meshes["leg_r"], Vector3.ZERO, body_mat)
	if meshes.has("foot_l"):
		var fl := _pivot(root, "FootL", meshes.get("foot_pos_l", Vector3(-0.42, 0.24, 0.08)))
		_mesh_node(fl, "FootLMesh", meshes["foot_l"], Vector3.ZERO, body_mat)
	if meshes.has("foot_r"):
		var fr := _pivot(root, "FootR", meshes.get("foot_pos_r", Vector3(0.42, 0.24, 0.08)))
		_mesh_node(fr, "FootRMesh", meshes["foot_r"], Vector3.ZERO, body_mat)
	return root


static func _boss_meshes(kind: String) -> Dictionary:
	if _boss_cache.has(kind):
		return _boss_cache[kind]
	var body := _batch()
	var arm_l := _batch()
	var arm_r := _batch()
	var arm_r_glow := _batch()
	var leg_l := _batch()
	var leg_r := _batch()
	var foot_l := _batch()
	var foot_r := _batch()
	var glow := _batch()
	var stone := _batch()

	var out := {}
	if kind == "colossus":
		_build_colossus(body, arm_l, arm_r, arm_r_glow,
			leg_l, leg_r, foot_l, foot_r, glow)
		out["body_y"] = 1.25
		out["arm_pos_l"] = Vector3(-0.9, 2.18, 0.02)
		out["arm_pos_r"] = Vector3(0.9, 2.18, 0.02)
		out["leg_pos_l"] = Vector3(-0.5, 1.0, 0.02)
		out["leg_pos_r"] = Vector3(0.5, 1.0, 0.02)
		out["foot_pos_l"] = Vector3(-0.52, 0.26, 0.08)
		out["foot_pos_r"] = Vector3(0.52, 0.26, 0.08)
	else:
		_boss_common(body, arm_l, arm_r, foot_l, foot_r, glow)
		out["body_y"] = 1.2
		match kind:
			"oracle":
				_b_cyl(body, 0.52, 0.8, 1.02, Vector3(0.0, 0.62, 0.0), _shade(0.85), Vector3(0.0, 0.2, 0.0), 9)
				_b_sphere(glow, 0.09, Vector3(0.0, 2.24, 0.425), Color(0.92, 0.55, 1.0), 8)
				_b_torus(glow, 0.43, Vector3(0.0, 2.57, 0.0), Color(0.78, 0.45, 1.0), Vector3(1.0, 0.5, 1.0))
				# Посох Оракула в правой руке.
				_b_cyl(arm_r, 0.045, 0.055, 1.0, Vector3(0.0, 0.15, 0.0), Color(0.36, 0.26, 0.4), Vector3.ZERO, 7)
				_b_sphere(arm_r_glow, 0.16, Vector3(0.0, 0.7, 0.0), Color(0.82, 0.45, 1.0), 9)
			"boss":
				# 1–2 каменные пластины поверх paint-силуэта: акцент общего стиля.
				_b_box(stone, Vector3(0.86, 0.62, 0.16), Vector3(0.0, 1.55, 0.5), _shade(0.9), Vector3(0.0, 0.0, 0.04))
				_b_box(stone, Vector3(0.52, 0.18, 0.56), Vector3(-0.7, 2.02, 0.0), _shade(0.8), Vector3(0.0, 0.0, 0.18))
			_:
				for side in [-1.0, 1.0]:
					_b_cone(body, 0.11, 0.36, Vector3(0.72 * side, 2.13, 0.0), _shade(0.9), Vector3(0.0, 0.0, 0.32 * side), 6)

	var bm := _commit(body)
	if bm != null:
		out["body"] = bm
	var alm := _commit(arm_l)
	if alm != null:
		out["arm_l"] = alm
	var arm := _commit(arm_r)
	if arm != null:
		out["arm_r"] = arm
	var arg := _commit(arm_r_glow)
	if arg != null:
		out["arm_r_glow"] = arg
	var llm := _commit(leg_l)
	if llm != null:
		out["leg_l"] = llm
	var lrm := _commit(leg_r)
	if lrm != null:
		out["leg_r"] = lrm
	var flm := _commit(foot_l)
	if flm != null:
		out["foot_l"] = flm
	var frm := _commit(foot_r)
	if frm != null:
		out["foot_r"] = frm
	var gm := _commit(glow)
	if gm != null:
		out["glow"] = gm
	var sm := _commit(stone)
	if sm != null:
		out["stone"] = sm
	_boss_cache[kind] = out
	return out


## Общая база босса/оракула — прежний paint-силуэт без изменений.
static func _boss_common(body: Array, arm_l: Array, arm_r: Array, foot_l: Array, foot_r: Array, glow: Array) -> void:
	# Тело: торс, голова, рога, броня.
	_b_box(body, Vector3(1.3, 1.7, 0.95), Vector3(0.0, 1.1, 0.0), _shade(0.95))
	_b_box(body, Vector3(1.4, 0.85, 1.0), Vector3(0.0, 1.25, 0.0), _shade(0.68))
	_b_box(body, Vector3(1.44, 0.15, 1.02), Vector3(0.0, 0.62, 0.0), _shade(0.38))
	_b_sphere(body, 0.42, Vector3(0.0, 2.15, 0.0), _shade(1.0), 10)
	_b_box(body, Vector3(0.2, 0.48, 0.2), Vector3(-0.3, 2.46, 0.0), Color(0.92, 0.87, 0.72), Vector3(0.0, 0.0, 0.36))
	_b_box(body, Vector3(0.2, 0.48, 0.2), Vector3(0.3, 2.46, 0.0), Color(0.92, 0.87, 0.72), Vector3(0.0, 0.0, -0.36))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.46, 0.3, 0.58), Vector3(0.72 * side, 1.92, 0.0), _shade(0.5))

	# Руки и кулаки (пивот в плече).
	for side in [-1.0, 1.0]:
		var arm: Array = arm_l if side < 0.0 else arm_r
		_b_box(arm, Vector3(0.28, 0.82, 0.32), Vector3(0.0, -0.38, 0.0), _shade(0.72))
		_b_box(arm, Vector3(0.38, 0.32, 0.4), Vector3(0.0, -0.84, 0.04), _shade(0.6))

	# Ступни (пивот у земли).
	_b_box(foot_l, Vector3(0.4, 0.18, 0.54), Vector3(0.0, -0.11, 0.08), _shade(0.46))
	_b_box(foot_r, Vector3(0.4, 0.18, 0.54), Vector3(0.0, -0.11, 0.08), _shade(0.46))

	# Глаза.
	for side in [-1.0, 1.0]:
		_b_sphere(glow, 0.055, Vector3(0.14 * side, 2.16, 0.425), Color(1.0, 0.42, 0.22), 6)


## Колосс: слоистый каменный торс, маленькая голова под надбровной плитой,
## тяжёлые кулаки и отдельные ноги/ступни на пивотах LegL/R и FootL/R.
static func _build_colossus(
	body: Array, arm_l: Array, arm_r: Array, arm_r_glow: Array,
	leg_l: Array, leg_r: Array, foot_l: Array, foot_r: Array, glow: Array
) -> void:
	# --- ступни-«сапоги»: широкая база + высокая манжета, скрывающая низ голени.
	for side in [-1.0, 1.0]:
		var f: Array = foot_l if side < 0.0 else foot_r
		_b_box(f, Vector3(0.6, 0.28, 0.82), Vector3(0.0, -0.09, 0.12), _shade(0.52))
		_b_box(f, Vector3(0.52, 0.2, 0.28), Vector3(0.0, -0.11, 0.55), _shade(0.66))
		_b_box(f, Vector3(0.48, 0.2, 0.22), Vector3(0.0, -0.1, -0.23), _shade(0.38))
		_b_cyl(f, 0.27, 0.32, 0.34, Vector3(0.0, 0.17, 0.02), _shade(0.6), Vector3.ZERO, 8)
		_b_box(f, Vector3(0.36, 0.24, 0.14), Vector3(0.0, 0.19, 0.29), _shade(0.8))
		for i in 3:
			_b_box(f, Vector3(0.13, 0.12, 0.18), Vector3(-0.17 + 0.17 * float(i), -0.12, 0.64), _shade(0.82))
		_b_box(f, Vector3(0.22, 0.045, 0.24), Vector3(0.15, 0.07, 0.28), MOSS)

	# --- ноги (пивот в бедре): тёмные сферы-суставы между плитами.
	for side in [-1.0, 1.0]:
		var lg: Array = leg_l if side < 0.0 else leg_r
		_b_sphere(lg, 0.22, Vector3(0.0, 0.08, 0.02), JOINT, 8)
		_b_box(lg, Vector3(0.5, 0.42, 0.52), Vector3(0.0, -0.1, 0.02), _shade(0.78))
		_b_box(lg, Vector3(0.42, 0.3, 0.14), Vector3(0.0, -0.09, 0.3), _shade(0.98))
		_b_sphere(lg, 0.19, Vector3(0.0, -0.34, 0.03), JOINT, 8)
		_b_cyl(lg, 0.17, 0.22, 0.24, Vector3(0.0, -0.48, 0.02), _shade(0.68), Vector3.ZERO, 8)
		_b_box(lg, Vector3(0.3, 0.16, 0.12), Vector3(0.0, -0.46, 0.23), _shade(0.9))
		_b_sphere(lg, 0.13, Vector3(0.0, -0.62, 0.03), JOINT, 7)
		_b_box(lg, Vector3(0.18, 0.16, 0.04), Vector3(0.14, -0.02, 0.37), MOSS_LIGHT)

	# --- таз, пояс, тёмный сустав между плитами.
	_b_box(body, Vector3(1.14, 0.5, 0.92), Vector3(0.0, 1.24, 0.0), _shade(0.66))
	_b_box(body, Vector3(0.84, 0.3, 0.16), Vector3(0.0, 1.18, 0.47), _shade(0.82))
	_b_box(body, Vector3(0.4, 0.36, 0.2), Vector3(0.0, 1.08, 0.4), _shade(0.5), Vector3(0.12, 0.0, 0.0))
	_b_box(body, Vector3(0.94, 0.12, 0.78), Vector3(0.0, 1.48, 0.0), JOINT)
	_b_box(body, Vector3(0.26, 0.18, 0.05), Vector3(-0.3, 1.3, 0.55), MOSS)

	# --- живот: второй слой плит и боковые камни.
	_b_box(body, Vector3(1.12, 0.54, 0.84), Vector3(0.0, 1.7, 0.0), _shade(0.8))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.42, 0.22, 0.1), Vector3(0.23 * side, 1.7, 0.45), _shade(0.94))
		_b_box(body, Vector3(0.2, 0.36, 0.56), Vector3(0.61 * side, 1.72, 0.0), _shade(0.5))

	# --- грудь: широкий блок, нагрудные плиты, стержень и спинная плита.
	_b_box(body, Vector3(1.4, 0.78, 0.98), Vector3(0.0, 2.02, 0.0), _shade(1.0))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.54, 0.44, 0.18), Vector3(0.36 * side, 2.07, 0.48), _shade(1.0), Vector3(0.0, 0.12 * side, 0.0))
		_b_box(body, Vector3(0.2, 0.3, 0.1), Vector3(0.55 * side, 1.98, 0.48), _shade(0.72))
	_b_box(body, Vector3(0.16, 0.6, 0.12), Vector3(0.0, 2.02, 0.5), _shade(0.48))
	_b_box(body, Vector3(1.08, 0.7, 0.14), Vector3(0.0, 2.04, -0.5), _shade(0.6))

	# --- спинной хребет: три шипа наружу.
	for i in 3:
		var y := 1.62 + 0.28 * float(i)
		_b_cone(body, 0.1, 0.3, Vector3(0.0, y, -0.55), _shade(0.52), Vector3(-1.2, 0.0, 0.0), 6)

	# --- плечи: валуны, верхние пластины, внешние шипы и мох.
	for side in [-1.0, 1.0]:
		_b_sphere(body, 0.24, Vector3(0.9 * side, 2.18, 0.02), JOINT, 8)
		_b_box(body, Vector3(0.58, 0.5, 0.66), Vector3(0.84 * side, 2.32, -0.02), _shade(0.72), Vector3(0.0, 0.0, 0.2 * side))
		_b_box(body, Vector3(0.6, 0.13, 0.7), Vector3(0.87 * side, 2.55, -0.02), _shade(0.95), Vector3(0.0, 0.0, 0.16 * side))
		_b_cone(body, 0.12, 0.42, Vector3(1.02 * side, 2.48, -0.02), _shade(0.82), Vector3(0.0, 0.0, -1.05 * side), 7)
		_b_box(body, Vector3(0.3, 0.05, 0.34), Vector3(0.88 * side, 2.62, 0.0), MOSS, Vector3(0.0, 0.0, -0.1 * side))

	# --- шея и маленькая голова: надбровная плита, челюсть, виски.
	_b_cyl(body, 0.17, 0.2, 0.22, Vector3(0.0, 2.45, 0.02), JOINT, Vector3.ZERO, 7)
	_b_box(body, Vector3(0.46, 0.38, 0.44), Vector3(0.0, 2.63, 0.06), _shade(0.9))
	_b_box(body, Vector3(0.42, 0.16, 0.4), Vector3(0.0, 2.46, 0.1), _shade(0.5))
	_b_box(body, Vector3(0.28, 0.12, 0.2), Vector3(0.0, 2.42, 0.3), _shade(0.62))
	_b_box(body, Vector3(0.56, 0.13, 0.46), Vector3(0.0, 2.76, 0.08), _shade(0.68), Vector3(-0.08, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.1, 0.26, 0.3), Vector3(0.26 * side, 2.66, 0.06), _shade(0.6))

	# --- руки: верхняя плита, тёмный локоть, тяжёлое предплечье и кулак.
	for side in [-1.0, 1.0]:
		var arm: Array = arm_l if side < 0.0 else arm_r
		_b_cyl(arm, 0.18, 0.22, 0.56, Vector3(0.0, -0.3, 0.0), _shade(0.76), Vector3.ZERO, 8)
		_b_box(arm, Vector3(0.3, 0.12, 0.34), Vector3(0.0, -0.12, 0.0), JOINT)
		_b_sphere(arm, 0.2, Vector3(0.0, -0.6, 0.02), JOINT, 8)
		_b_cyl(arm, 0.22, 0.31, 0.64, Vector3(0.0, -0.94, 0.02), _shade(0.85), Vector3.ZERO, 8)
		_b_box(arm, Vector3(0.44, 0.42, 0.18), Vector3(0.0, -0.94, 0.26), _shade(1.0))
		_b_cyl(arm, 0.275, 0.275, 0.08, Vector3(0.0, -0.68, 0.02), JOINT, Vector3.ZERO, 8)
		_b_cyl(arm, 0.2, 0.2, 0.12, Vector3(0.0, -1.28, 0.03), JOINT, Vector3.ZERO, 8)
		_b_box(arm, Vector3(0.54, 0.48, 0.56), Vector3(0.0, -1.55, 0.04), _shade(0.86))
		for i in 4:
			_b_box(arm, Vector3(0.11, 0.14, 0.12), Vector3(-0.18 + 0.12 * float(i), -1.48, 0.33), _shade(1.0), Vector3(0.18, 0.0, 0.0))
		_b_box(arm, Vector3(0.16, 0.22, 0.3), Vector3(-0.3 * side, -1.6, 0.14), _shade(0.72))
		for i in 2:
			_b_cone(arm, 0.07, 0.2, Vector3(-0.14 + 0.28 * float(i), -1.5, 0.35), _shade(0.9), Vector3(PI * 0.5, 0.0, 0.0), 6)
		_b_box(arm, Vector3(0.06, 0.2, 0.16), Vector3(0.2 * side, -0.24, 0.02), MOSS)

	# --- эмиссивные трещины/руны: холодный циан, отдельный unshaded-меш.
	_b_seg(glow, Vector3(0.08, 1.6, 0.59), Vector3(-0.06, 1.9, 0.59), 0.035, GLOW_CYAN)
	_b_seg(glow, Vector3(-0.06, 1.9, 0.59), Vector3(0.1, 2.24, 0.59), 0.03, GLOW_CYAN)
	_b_seg(glow, Vector3(0.0, 2.0, 0.595), Vector3(0.36, 2.1, 0.57), 0.025, GLOW_CYAN)
	_b_seg(glow, Vector3(-0.02, 1.76, 0.585), Vector3(-0.28, 1.66, 0.57), 0.022, GLOW_CYAN)
	_b_seg(glow, Vector3(0.16, 1.24, 0.57), Vector3(-0.16, 1.22, 0.57), 0.028, GLOW_CYAN)
	_b_seg(glow, Vector3(0.0, 1.34, 0.57), Vector3(0.0, 1.12, 0.57), 0.026, GLOW_CYAN)
	for side in [-1.0, 1.0]:
		_b_seg(glow, Vector3(0.86 * side, 2.2, 0.32), Vector3(0.9 * side, 2.42, 0.32), 0.028, GLOW_CYAN)
		_b_sphere(glow, 0.05, Vector3(0.1 * side, 2.66, 0.3), GLOW_CORE, 7)
	_b_seg(glow, Vector3(-0.08, 2.5, 0.315), Vector3(0.08, 2.5, 0.315), 0.025, GLOW_CYAN)

	# Руны на правом предплечье и кулаке — двигаются вместе с ArmR.
	_b_seg(arm_r_glow, Vector3(0.02, -0.78, 0.36), Vector3(-0.05, -1.08, 0.36), 0.028, GLOW_CYAN)
	_b_seg(arm_r_glow, Vector3(-0.02, -0.94, 0.36), Vector3(0.12, -0.88, 0.36), 0.02, GLOW_CYAN)
	_b_seg(arm_r_glow, Vector3(0.0, -1.46, 0.41), Vector3(0.0, -1.62, 0.41), 0.03, GLOW_CORE)
	_b_seg(arm_r_glow, Vector3(-0.1, -1.54, 0.41), Vector3(0.1, -1.54, 0.41), 0.03, GLOW_CORE)


# ---------------------------------------------------------------- башня

static func build_tower(visual_root: Node3D, body_color: Color) -> void:
	if visual_root == null:
		return
	if not _tower_cache.has("body"):
		var body := _batch()
		_b_cyl(body, 1.1, 1.32, 0.6, Vector3(0.0, 0.3, 0.0), _shade(0.38), Vector3.ZERO, 10)
		_b_cyl(body, 0.56, 0.9, 2.2, Vector3(0.0, 1.7, 0.0), _shade(0.95), Vector3.ZERO, 10)
		_b_box(body, Vector3(1.5, 0.16, 1.5), Vector3(0.0, 2.85, 0.0), _shade(0.55))
		_tower_cache["body"] = _commit(body)
	if not _tower_cache.has("crystal"):
		var crystal := _batch()
		_b_sphere(crystal, 0.45, Vector3.ZERO, Color(1.0, 1.0, 1.0), 10)
		_tower_cache["crystal"] = _commit(crystal)
	if not _tower_cache.has("orbit"):
		var orbit := _batch()
		_b_torus(orbit, 0.9, Vector3.ZERO, Color(1.0, 1.0, 1.0))
		for i in 3:
			var angle := TAU * float(i) / 3.0
			_b_box(orbit, Vector3(0.15, 0.15, 0.15), Vector3(cos(angle) * 0.9, 0.0, sin(angle) * 0.9), Color(1.0, 1.0, 1.0), Vector3(0.0, angle, 0.0))
		_tower_cache["orbit"] = _commit(orbit)

	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	_mesh_node(root, "Body", _tower_cache["body"], Vector3.ZERO, tint_material(body_color))

	var crystal_pivot := _pivot(root, "CrystalPivot", Vector3(0.0, 3.1, 0.0))
	_mesh_node(crystal_pivot, "Crystal", _tower_cache["crystal"], Vector3.ZERO, glow_material(body_color.lightened(0.45)), false)

	var orbit := _pivot(root, "Orbit", Vector3(0.0, 2.35, 0.0))
	_mesh_node(orbit, "OrbitMesh", _tower_cache["orbit"], Vector3.ZERO, glow_material(body_color.darkened(0.05)), false)
