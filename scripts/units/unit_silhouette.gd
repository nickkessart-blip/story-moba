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
static var _glow_alpha_mat: StandardMaterial3D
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


## Башня: камень с сохранением цвета команды (без ухода в серый).
static func _tower_stone_material(color: Color) -> Material:
	var tint := color.lerp(Color(0.64, 0.62, 0.57), 0.30)
	tint = Color(tint.r * 1.55, tint.g * 1.50, tint.b * 1.42)
	return Cel.material("stone", tint, 0.9, 0.40, true, 3.0, 0.30)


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


## Полупрозрачный unshaded: призрачный «стенд» и подобные emissive-силуэты.
static func _glow_alpha_material() -> StandardMaterial3D:
	if _glow_alpha_mat != null:
		return _glow_alpha_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 1.0
	_glow_alpha_mat = m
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
#
# Иерархия пивотов (имена завязаны на Unit._cache_rig):
#   Silhouette
#   └─ BodyPivot                     дыхание/наклон корпуса
#      ├─ Body, Glow                статика: таз, торс, голова, суставы
#      ├─ CloakPivot → CloakMesh    плащ/волосы
#      ├─ ArmL/ArmR                 пивот в плече
#      │  ├─ ArmLUpper/ArmRUpper    плечо, наплечник, сустав локтя
#      │  └─ ElbowL/ElbowR          пивот в локте
#      │     ├─ ArmLLower/ArmRLower предплечье, наруч, кисть
#      │     └─ WeaponL/WeaponR     пивот в кисти (оружие)
#      └─ LegL/LegR                 пивот в бедре
#         ├─ LegLUpper/LegRUpper    бедро, сустав колена
#         └─ KneeL/KneeR            пивот в колене
#            ├─ LegLLower/LegRLower голень, лодыжка
#            └─ FootL/FootR          пивот в лодыжке
#               └─ FootLMesh/FootRMesh
#
# Торс/голова/суставы мержатся в один Body-меш. Отдельными остаются только
# анимируемые узлы (сегменты рук/ног, стопы, плащ, оружие) и emissive-меш.

const HIP_Y := 0.90
const SHOULDER_Y := 1.47
const ELBOW_DROP := 0.28
const HAND_IN_ELBOW := -0.32
const KNEE_DROP := 0.40
const ANKLE_DROP := 0.80


static func build_hero(visual_root: Node3D, base_color: Color, hero_id: String) -> Node3D:
	if visual_root == null:
		return null
	var meshes := _hero_meshes(hero_id)
	var shoulder_x: float = meshes.get("shoulder_x", 0.30)
	var hip_x: float = meshes.get("hip_x", 0.15)
	var arm_l_rot: Vector3 = meshes.get("arm_l_rot", Vector3.ZERO)
	var arm_r_rot: Vector3 = meshes.get("arm_r_rot", Vector3.ZERO)
	var elbow_l_rot: Vector3 = meshes.get("elbow_l_rot", Vector3.ZERO)
	var elbow_r_rot: Vector3 = meshes.get("elbow_r_rot", Vector3.ZERO)
	var knee_rot: Vector3 = meshes.get("knee_rot", Vector3.ZERO)
	var weapon_r_rot: Vector3 = meshes.get("weapon_r_rot", Vector3.ZERO)
	var weapon_l_rot: Vector3 = meshes.get("weapon_l_rot", Vector3.ZERO)

	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)

	var body_pivot := _pivot(root, "BodyPivot", Vector3(0.0, HIP_Y, 0.0))
	if meshes.has("body"):
		_skin_node(body_pivot, "Body", meshes["body"], Vector3(0.0, -HIP_Y, 0.0), base_color)
	if meshes.has("glow"):
		var glow_mat: Material = _glow_alpha_material() if bool(meshes.get("glow_alpha", false)) else _unshaded_material()
		_mesh_node(body_pivot, "Glow", meshes["glow"], Vector3(0.0, -HIP_Y, 0.0), glow_mat, false)

	var cloak_pivot := _pivot(body_pivot, "CloakPivot", Vector3(0.0, 0.52, -0.14))
	if meshes.has("cloak"):
		_skin_node(cloak_pivot, "CloakMesh", meshes["cloak"], Vector3.ZERO, base_color)

	# --- руки: плечо → локоть → кисть/оружие.
	var arm_l := _pivot(body_pivot, "ArmL", Vector3(-shoulder_x, SHOULDER_Y - HIP_Y, 0.0))
	var arm_r := _pivot(body_pivot, "ArmR", Vector3(shoulder_x, SHOULDER_Y - HIP_Y, 0.0))
	arm_l.rotation = arm_l_rot
	arm_r.rotation = arm_r_rot
	if meshes.has("arm_up_l"):
		_skin_node(arm_l, "ArmLUpper", meshes["arm_up_l"], Vector3.ZERO, base_color)
	if meshes.has("arm_up_r"):
		_skin_node(arm_r, "ArmRUpper", meshes["arm_up_r"], Vector3.ZERO, base_color)

	var elbow_l := _pivot(arm_l, "ElbowL", Vector3(0.0, -ELBOW_DROP, 0.0))
	var elbow_r := _pivot(arm_r, "ElbowR", Vector3(0.0, -ELBOW_DROP, 0.0))
	elbow_l.rotation = elbow_l_rot
	elbow_r.rotation = elbow_r_rot
	if meshes.has("arm_low_l"):
		_skin_node(elbow_l, "ArmLLower", meshes["arm_low_l"], Vector3.ZERO, base_color)
	if meshes.has("arm_low_r"):
		_skin_node(elbow_r, "ArmRLower", meshes["arm_low_r"], Vector3.ZERO, base_color)

	# --- ноги: бедро → колено → стопа.
	var leg_l := _pivot(body_pivot, "LegL", Vector3(-hip_x, 0.0, 0.0))
	var leg_r := _pivot(body_pivot, "LegR", Vector3(hip_x, 0.0, 0.0))
	if meshes.has("leg_up"):
		_skin_node(leg_l, "LegLUpper", meshes["leg_up"], Vector3.ZERO, base_color)
		_skin_node(leg_r, "LegRUpper", meshes["leg_up"], Vector3.ZERO, base_color)

	var knee_l := _pivot(leg_l, "KneeL", Vector3(0.0, -KNEE_DROP, 0.01))
	var knee_r := _pivot(leg_r, "KneeR", Vector3(0.0, -KNEE_DROP, 0.01))
	knee_l.rotation = knee_rot
	knee_r.rotation = knee_rot
	if meshes.has("leg_low"):
		_skin_node(knee_l, "LegLLower", meshes["leg_low"], Vector3.ZERO, base_color)
		_skin_node(knee_r, "LegRLower", meshes["leg_low"], Vector3.ZERO, base_color)

	var foot_l := _pivot(knee_l, "FootL", Vector3(0.0, -(ANKLE_DROP - KNEE_DROP), 0.01))
	var foot_r := _pivot(knee_r, "FootR", Vector3(0.0, -(ANKLE_DROP - KNEE_DROP), 0.01))
	if meshes.has("foot_l"):
		_skin_node(foot_l, "FootLMesh", meshes["foot_l"], Vector3.ZERO, base_color)
	if meshes.has("foot_r"):
		_skin_node(foot_r, "FootRMesh", meshes["foot_r"], Vector3.ZERO, base_color)

	# --- оружие: пивот в кисти, ребёнок локтя (идёт за предплечьем).
	var hand := Vector3(0.0, HAND_IN_ELBOW, 0.025)
	if meshes.has("weapon_r"):
		var wr := _pivot(elbow_r, "WeaponR", hand)
		wr.rotation = weapon_r_rot
		_mesh_node(wr, "WeaponRMesh", meshes["weapon_r"], Vector3.ZERO, _abs_material(), false)
		if meshes.has("weapon_r_glow"):
			_mesh_node(wr, "WeaponRGlow", meshes["weapon_r_glow"], Vector3.ZERO, _unshaded_material(), false)
	if meshes.has("weapon_l"):
		var wl := _pivot(elbow_l, "WeaponL", hand)
		wl.rotation = weapon_l_rot
		_mesh_node(wl, "WeaponLMesh", meshes["weapon_l"], Vector3.ZERO, _abs_material(), false)
	return root


## Меш с материалом скина: при смене скина меняем только материал, не геометрию.
static func _skin_node(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, base_color: Color) -> MeshInstance3D:
	var mi := _mesh_node(parent, node_name, mesh, pos, tint_material(base_color))
	mi.set_meta("skin", true)
	return mi


## Смена скина: геометрию не пересобираем, меняем материал всех «кожаных» мешей.
static var _glow_tint_cache: Dictionary = {}


static func _tint_glow(base: Material, accent: Color) -> Material:
	if base is StandardMaterial3D:
		var key := "%s|%s" % [base.get_instance_id(), accent.to_html()]
		if _glow_tint_cache.has(key):
			return _glow_tint_cache[key]
		var m := base.duplicate() as StandardMaterial3D
		m.albedo_color = accent
		_glow_tint_cache[key] = m
		return m
	var fallback := StandardMaterial3D.new()
	fallback.albedo_color = accent
	fallback.vertex_color_use_as_albedo = true
	fallback.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return fallback


## color — тело/плащ, accent — свечение глаз/рун/оружия (2 скина).
static func apply_skin(visual_root: Node3D, color: Color, accent := Color.WHITE) -> void:
	if visual_root == null:
		return
	var mat := tint_material(color)
	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if bool(n.get_meta("skin", false)):
				mi.material_override = mat
			elif accent != Color.WHITE and (n.name == "Glow" or String(n.name).ends_with("Glow")):
				mi.material_override = _tint_glow(mi.material_override, accent)
		for c in n.get_children():
			stack.append(c)


static func _hero_spec(hero_id: String) -> Dictionary:
	var s := {
		"bulk": 1.0,
		"shoulder_x": 0.30,
		"hip_x": 0.15,
		"head_r": 0.13,
		"head_y": 1.70,
		"plate": 0.90,
		"dark": 0.30,
	}
	match hero_id:
		"atlas":
			s["bulk"] = 1.20
			s["shoulder_x"] = 0.36
			s["hip_x"] = 0.17
			s["head_r"] = 0.135
			s["plate"] = 0.92
			s["arm_l_rot"] = Vector3(0.0, 0.0, -0.14)
			s["arm_r_rot"] = Vector3(0.0, 0.0, 0.04)
			s["weapon_r_rot"] = Vector3(-0.18, 0.0, 0.0)
		"rin":
			s["bulk"] = 0.88
			s["shoulder_x"] = 0.26
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.88
		"kenta":
			s["bulk"] = 0.98
			s["plate"] = 0.60
			s["dark"] = 0.20
		"grom":
			s["bulk"] = 1.22
			s["shoulder_x"] = 0.36
			s["hip_x"] = 0.18
			s["head_r"] = 0.135
			s["plate"] = 0.34
			s["dark"] = 0.18
			s["weapon_r_rot"] = Vector3(-0.20, 0.0, 0.0)
		"mira":
			s["bulk"] = 0.94
			s["shoulder_x"] = 0.28
			s["plate"] = 0.80
		"ten":
			s["bulk"] = 0.88
			s["shoulder_x"] = 0.27
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.38
			s["dark"] = 0.16
		"varg":
			s["bulk"] = 1.22
			s["shoulder_x"] = 0.35
			s["hip_x"] = 0.17
			s["head_r"] = 0.13
			s["plate"] = 0.34
			s["dark"] = 0.16
			s["weapon_r_rot"] = Vector3(-0.55, 0.0, 0.0)
		"tkach":
			s["bulk"] = 0.92
			s["shoulder_x"] = 0.28
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.90
			s["dark"] = 0.24
			s["weapon_r_rot"] = Vector3(-0.18, 0.0, 0.0)
		"bagram":
			s["bulk"] = 1.00
			s["shoulder_x"] = 0.31
			s["hip_x"] = 0.16
			s["head_r"] = 0.13
			s["plate"] = 0.62
			s["dark"] = 0.22
			s["weapon_r_rot"] = Vector3(-0.10, 0.0, 0.0)
		"zvezdny":
			s["bulk"] = 1.14
			s["shoulder_x"] = 0.34
			s["hip_x"] = 0.17
			s["head_r"] = 0.135
			s["plate"] = 0.42
			s["dark"] = 0.18
			s["weapon_r_rot"] = Vector3(-0.12, 0.0, 0.0)
			s["glow_alpha"] = true
		"assassin":
			s["bulk"] = 0.98
			s["shoulder_x"] = 0.29
			s["hip_x"] = 0.15
			s["head_r"] = 0.12
			s["plate"] = 0.88
			s["dark"] = 0.20
			s["weapon_r_rot"] = Vector3(-0.12, 0.0, 0.0)
			s["weapon_l_rot"] = Vector3(-0.12, 0.0, 0.0)
		"lis":
			s["bulk"] = 0.90
			s["shoulder_x"] = 0.27
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.88
			s["dark"] = 0.20
			s["weapon_r_rot"] = Vector3(-0.10, 0.0, 0.0)
	return s


static func _hero_meshes(hero_id: String) -> Dictionary:
	if _hero_cache.has(hero_id):
		return _hero_cache[hero_id]
	var s := _hero_spec(hero_id)
	var body := _batch()
	var arm_up_l := _batch()
	var arm_up_r := _batch()
	var arm_low_l := _batch()
	var arm_low_r := _batch()
	var leg_up := _batch()
	var leg_low := _batch()
	var foot := _batch()
	var cloak := _batch()
	var wr := _batch()
	var wl := _batch()
	var wr_glow := _batch()
	var glow := _batch()

	_hero_base(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, foot, s)
	match hero_id:
		"atlas":
			_build_atlas(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, wr, glow, s)
		"kenta":
			_build_kenta(body, cloak, wr, wl, glow, s)
		"rin":
			_build_rin(body, cloak, wr, wl, glow, s)
		"mira":
			_build_mira(body, cloak, wr, wr_glow, glow, s)
		"grom":
			_build_grom(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, wr, glow, s)
		"ten":
			_build_ten(body, cloak, wr, wl, glow, s)
		"varg":
			_build_varg(body, arm_low_l, cloak, wr, glow, s)
		"tkach":
			_build_tkach(body, arm_low_l, arm_low_r, wr, glow, s)
		"bagram":
			_build_bagram(body, arm_low_l, arm_low_r, cloak, wr, glow, s)
		"zvezdny":
			_build_zvezdny(body, arm_up_l, arm_up_r, wr, glow, s)
		"assassin":
			_build_assassin(body, arm_low_l, arm_low_r, cloak, wr, wl, glow, s)
		"lis":
			_build_lis(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, wr, wr_glow, glow, s)
		_:
			_build_atlas(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, wr, glow, s)

	var out := {
		"shoulder_x": float(s["shoulder_x"]),
		"hip_x": float(s["hip_x"]),
		"arm_l_rot": s.get("arm_l_rot", Vector3.ZERO),
		"arm_r_rot": s.get("arm_r_rot", Vector3.ZERO),
		"elbow_l_rot": Vector3(-0.10, 0.0, 0.0),
		"elbow_r_rot": Vector3(-0.10, 0.0, 0.0),
		"knee_rot": Vector3(0.04, 0.0, 0.0),
		"weapon_r_rot": s.get("weapon_r_rot", Vector3.ZERO),
		"weapon_l_rot": s.get("weapon_l_rot", Vector3.ZERO),
		"glow_alpha": bool(s.get("glow_alpha", false)),
	}
	var bm := _commit(body)
	if bm != null:
		out["body"] = bm
	var cm := _commit(cloak)
	if cm != null:
		out["cloak"] = cm
	var aul := _commit(arm_up_l)
	if aul != null:
		out["arm_up_l"] = aul
	var aur := _commit(arm_up_r)
	if aur != null:
		out["arm_up_r"] = aur
	var allm := _commit(arm_low_l)
	if allm != null:
		out["arm_low_l"] = allm
	var alrm := _commit(arm_low_r)
	if alrm != null:
		out["arm_low_r"] = alrm
	var lu := _commit(leg_up)
	if lu != null:
		out["leg_up"] = lu
	var llm := _commit(leg_low)
	if llm != null:
		out["leg_low"] = llm
	var ftm := _commit(foot)
	if ftm != null:
		out["foot_l"] = ftm
		out["foot_r"] = ftm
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


## Общий гуманоид: голова ≈1/7 роста, плечи шире бёдер, локти/колени посередине,
## тёмные суставы-сферы, стопы на земле (Y=0).
static func _hero_base(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, foot: Array, s: Dictionary
) -> void:
	var bulk := float(s["bulk"])
	var sw := float(s["shoulder_x"])
	var hw := float(s["hip_x"])
	var hr := float(s["head_r"])
	var hy := float(s["head_y"])
	var plate := float(s["plate"])
	var dark := float(s["dark"])

	# Таз, пояс, живот.
	_b_box(body, Vector3(0.40 * bulk, 0.20, 0.28 * bulk), Vector3(0.0, 0.97, 0.0), _shade(0.48))
	_b_box(body, Vector3(0.42 * bulk, 0.09, 0.30 * bulk), Vector3(0.0, 1.06, 0.0), _shade(dark))
	_b_box(body, Vector3(0.34 * bulk, 0.20, 0.25 * bulk), Vector3(0.0, 1.17, 0.0), _shade(0.60))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.14 * bulk, 0.20, 0.22 * bulk), Vector3(0.16 * bulk * side, 0.88, 0.01), _shade(0.38), Vector3(0.0, 0.0, -0.16 * side))

	# Грудная клетка, нагрудная плита, «рёбра» пресса и спинная пластина.
	_b_box(body, Vector3(0.48 * bulk, 0.26, 0.29 * bulk), Vector3(0.0, 1.32, 0.0), _shade(plate))
	_b_box(body, Vector3(0.52 * bulk, 0.13, 0.30 * bulk), Vector3(0.0, 1.44, 0.0), _shade(minf(1.0, plate + 0.12)))
	_b_box(body, Vector3(0.33 * bulk, 0.27, 0.05), Vector3(0.0, 1.33, 0.155 * bulk), _shade(minf(1.0, plate + 0.08)))
	for i in 3:
		_b_box(body, Vector3(0.17 * bulk, 0.03, 0.03), Vector3(0.0, 1.19 + 0.065 * float(i), 0.145 * bulk), _shade(plate * 0.9))
	_b_box(body, Vector3(0.38 * bulk, 0.34, 0.05), Vector3(0.0, 1.33, -0.16 * bulk), _shade(plate * 0.6))

	# Суставы плеч и бёдер: тёмные сферы, выступающие между плитами.
	for side in [-1.0, 1.0]:
		_b_sphere(body, 0.088 * bulk, Vector3(sw * side, SHOULDER_Y, 0.0), JOINT, 8)
		_b_box(body, Vector3(0.13 * bulk, 0.08, 0.18 * bulk), Vector3((sw - 0.07) * side, SHOULDER_Y + 0.04, 0.0), _shade(0.62))
		_b_sphere(body, 0.078 * bulk, Vector3(hw * side, HIP_Y, 0.0), JOINT, 8)

	# Шея и голова (≈1/7 роста). Лицо не рисуем: только маска и глаза.
	_b_cyl(body, 0.06 * bulk, 0.08 * bulk, 0.12, Vector3(0.0, 1.56, 0.0), JOINT, Vector3.ZERO, 7)
	_b_sphere(body, hr, Vector3(0.0, hy, 0.0), _shade(0.92), 10)
	_b_box(body, Vector3(hr * 1.25, hr * 0.50, hr * 0.85), Vector3(0.0, hy - hr * 0.55, hr * 0.18), _shade(0.72))
	_b_box(body, Vector3(hr * 1.40, hr * 0.20, hr * 0.35), Vector3(0.0, hy + hr * 0.42, hr * 0.78), _shade(0.55))
	_b_box(body, Vector3(hr * 1.05, hr * 0.42, 0.025), Vector3(0.0, hy - hr * 0.02, hr * 0.96), _shade(0.10))

	_arm_upper(arm_up_l, s)
	_arm_upper(arm_up_r, s)
	_arm_lower(arm_low_l, s)
	_arm_lower(arm_low_r, s)
	_leg_upper(leg_up, s)
	_leg_lower(leg_low, s)
	_foot_base(foot, s)


## Верх руки: пивот в плече, сустав локтя на середине. Одинаково для L/R.
static func _arm_upper(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	# Наплечник и плечевой сустав.
	_b_box(batch, Vector3(0.18 * bulk, 0.10, 0.24 * bulk), Vector3(0.0, -0.02, 0.0), _shade(0.62))
	_b_box(batch, Vector3(0.19 * bulk, 0.04, 0.25 * bulk), Vector3(0.0, 0.035, 0.0), _shade(0.85))
	_b_sphere(batch, 0.055 * bulk, Vector3.ZERO, JOINT, 7)
	_b_cyl(batch, 0.062 * bulk, 0.052 * bulk, 0.26, Vector3(0.0, -0.15, 0.0), _shade(0.70), Vector3.ZERO, 7)
	_b_box(batch, Vector3(0.11 * bulk, 0.16, 0.12 * bulk), Vector3(0.0, -0.18, 0.01), _shade(0.78))
	# Сустав локтя остаётся на плечевой части, чтобы не рвать силуэт при сгибе.
	_b_sphere(batch, 0.058 * bulk, Vector3(0.0, -ELBOW_DROP, 0.01), JOINT, 7)


## Низ руки (меш ребёнка Elbow): координаты от локтя.
static func _arm_lower(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_cyl(batch, 0.058 * bulk, 0.044 * bulk, 0.24, Vector3(0.0, -0.13, 0.005), _shade(0.74), Vector3.ZERO, 7)
	_b_box(batch, Vector3(0.12 * bulk, 0.16, 0.13 * bulk), Vector3(0.0, -0.15, 0.012), _shade(0.88))
	_b_sphere(batch, 0.042 * bulk, Vector3(0.0, -0.26, 0.02), JOINT, 6)
	_b_box(batch, Vector3(0.08 * bulk, 0.10, 0.10 * bulk), Vector3(0.0, HAND_IN_ELBOW, 0.025), _shade(0.50))


## Верх ноги: пивот в бедре, сустав колена на середине.
static func _leg_upper(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_sphere(batch, 0.075 * bulk, Vector3.ZERO, JOINT, 7)
	_b_cyl(batch, 0.082 * bulk, 0.062 * bulk, 0.36, Vector3(0.0, -0.20, 0.0), _shade(0.70), Vector3.ZERO, 7)
	_b_box(batch, Vector3(0.14 * bulk, 0.20, 0.05), Vector3(0.0, -0.20, 0.065 * bulk), _shade(0.86))
	# Коленный сустав не вращается вместе с голенью.
	_b_sphere(batch, 0.066 * bulk, Vector3(0.0, -KNEE_DROP, 0.01), JOINT, 7)
	_b_box(batch, Vector3(0.12 * bulk, 0.10, 0.06), Vector3(0.0, -KNEE_DROP, 0.075 * bulk), _shade(0.96))


## Низ ноги (меш ребёнка Knee): координаты от колена.
static func _leg_lower(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_cyl(batch, 0.064 * bulk, 0.048 * bulk, 0.36, Vector3(0.0, -0.19, -0.005), _shade(0.64), Vector3.ZERO, 7)
	_b_box(batch, Vector3(0.11 * bulk, 0.20, 0.05), Vector3(0.0, -0.18, 0.06 * bulk), _shade(0.80))
	_b_sphere(batch, 0.046 * bulk, Vector3(0.0, -(ANKLE_DROP - KNEE_DROP), 0.0), JOINT, 6)


## Стопа: пивот в лодыжке, подошва на земле (низ ≈ Y 0).
static func _foot_base(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_box(batch, Vector3(0.13 * bulk, 0.08, 0.22 * bulk), Vector3(0.0, -0.055, 0.06), _shade(0.46))
	_b_box(batch, Vector3(0.11 * bulk, 0.06, 0.09 * bulk), Vector3(0.0, -0.065, 0.19), _shade(0.60))
	_b_box(batch, Vector3(0.13 * bulk, 0.03, 0.10 * bulk), Vector3(0.0, -0.085, -0.05), _shade(0.32))


static func _eyes(glow: Array, s: Dictionary, color: Color, one_eye := false) -> void:
	var hr := float(s["head_r"])
	var hy := float(s["head_y"])
	var bulk := float(s["bulk"])
	for side in [-1.0, 1.0]:
		if one_eye and side > 0.0:
			continue
		_b_sphere(glow, 0.020 * bulk, Vector3(0.048 * bulk * side, hy + 0.008, hr * 1.10), color, 6)


static func _build_atlas(body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array, wr: Array, glow: Array, s: Dictionary) -> void:
	# Грудь: решётка, красные плиты, золотые кромки, выхлопы за плечами.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.20, 0.15, 0.05), Vector3(0.16 * side, 1.37, 0.17), Color(0.92, 0.30, 0.22))
		_b_box(body, Vector3(0.19, 0.04, 0.055), Vector3(0.16 * side, 1.45, 0.172), GOLD)
		_b_box(body, Vector3(0.04, 0.10, 0.05), Vector3(0.24 * side, 1.24, 0.17), _shade(0.20))
		_b_cyl(body, 0.032, 0.040, 0.20, Vector3(0.25 * side, 1.60, -0.17), _shade(0.42), Vector3(0.0, 0.0, 0.22 * side), 6)
	for i in 4:
		_b_box(body, Vector3(0.032, 0.13, 0.045), Vector3(-0.09 + 0.06 * float(i), 1.41, 0.178), GOLD)
	_b_box(body, Vector3(0.22, 0.13, 0.03), Vector3(0.0, 1.34, 0.182), _shade(0.25))
	# Шлем с гребнями и «ушами».
	_b_box(body, Vector3(0.21, 0.13, 0.22), Vector3(0.0, 1.80, -0.01), _shade(0.98))
	for i in 3:
		_b_box(body, Vector3(0.028, 0.16 - 0.03 * float(i), 0.16), Vector3(-0.055 + 0.055 * float(i), 1.88, -0.04), GOLD, Vector3(0.0, 0.0, 0.12 - 0.12 * float(i)))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.10, 0.06), Vector3(0.115 * side, 1.76, 0.06), _shade(0.72))
	# Визор-полоска и две яркие точки.
	_b_box(glow, Vector3(0.15, 0.03, 0.02), Vector3(0.0, 1.735, 0.139), Color(0.70, 0.92, 1.0))
	for side in [-1.0, 1.0]:
		_b_sphere(glow, 0.016, Vector3(0.055 * side, 1.735, 0.145), Color(0.88, 0.98, 1.0), 6)
	# Тяжёлые наплечники (верх руки).
	for br in [arm_up_l, arm_up_r]:
		_b_box(br, Vector3(0.22, 0.12, 0.27), Vector3(0.0, -0.01, 0.0), _shade(0.74))
		_b_box(br, Vector3(0.24, 0.05, 0.29), Vector3(0.0, 0.05, 0.0), GOLD)
	# Тяжёлые предплечья (низ руки, от локтя).
	for br in [arm_low_l, arm_low_r]:
		_b_box(br, Vector3(0.15, 0.17, 0.16), Vector3(0.0, -0.15, 0.012), _shade(0.96))
		_b_box(br, Vector3(0.16, 0.045, 0.17), Vector3(0.0, -0.24, 0.012), GOLD)
	# Щит в левой руке — двигается вместе с ElbowL.
	_b_box(arm_low_l, Vector3(0.38, 0.52, 0.07), Vector3(-0.14, -0.16, 0.05), _shade(0.88), Vector3(0.0, 0.16, 0.05))
	_b_box(arm_low_l, Vector3(0.42, 0.56, 0.03), Vector3(-0.14, -0.16, 0.015), _shade(0.30), Vector3(0.0, 0.16, 0.05))
	_b_sphere(arm_low_l, 0.080, Vector3(-0.14, -0.16, 0.10), GOLD, 8)
	# Молот.
	_b_cyl(wr, 0.045, 0.055, 0.92, Vector3(0.0, -0.12, 0.0), Color(0.30, 0.22, 0.16), Vector3.ZERO, 6)
	_b_box(wr, Vector3(0.36, 0.26, 0.24), Vector3(0.0, -0.68, 0.0), Color(0.62, 0.68, 0.75))
	_b_box(wr, Vector3(0.38, 0.07, 0.26), Vector3(0.0, -0.68, 0.0), GOLD)
	_b_box(wr, Vector3(0.10, 0.12, 0.10), Vector3(0.0, -0.87, 0.0), Color(0.36, 0.32, 0.28))


static func _build_kenta(body: Array, cloak: Array, wr: Array, wl: Array, glow: Array, s: Dictionary) -> void:
	# Кольчуга/кожа: тёмные слои, диагональные ремни, медальон.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.055, 0.30, 0.05), Vector3(0.12 * side, 1.33, 0.16), _shade(0.30), Vector3(0.0, 0.0, 0.55 * side))
		_b_box(body, Vector3(0.18, 0.06, 0.31), Vector3(0.0, 1.50, 0.0), _shade(0.42))
	_b_box(body, Vector3(0.30, 0.05, 0.27), Vector3(0.0, 1.08, 0.0), Color(0.55, 0.42, 0.26))
	_b_sphere(glow, 0.024, Vector3(0.0, 1.40, 0.19), Color(1.0, 0.86, 0.35), 6)
	# Белые волосы: шапка, пряди, хвост.
	_b_box(body, Vector3(0.24, 0.16, 0.24), Vector3(0.0, 1.82, -0.02), Color(0.92, 0.93, 0.92))
	for side in [-1.0, 1.0]:
		_b_cone(body, 0.05, 0.26, Vector3(0.08 * side, 1.86, -0.08), Color(0.90, 0.91, 0.90), Vector3(-0.35, 0.0, 0.18 * side), 6)
	_b_cone(body, 0.07, 0.44, Vector3(0.0, 1.62, -0.20), Color(0.86, 0.87, 0.86), Vector3(2.55, 0.0, 0.0), 7)
	_eyes(glow, s, Color(1.0, 0.86, 0.25))
	# Ножны крест-накрест за спиной.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.55, 0.05), Vector3(0.14 * side, 1.50, -0.21), _shade(0.28), Vector3(0.15, 0.0, 0.5 * side))
		_b_box(body, Vector3(0.035, 0.20, 0.035), Vector3(0.31 * side, 1.80, -0.24), _shade(0.68), Vector3(0.15, 0.0, 0.5 * side))
		_b_box(body, Vector3(0.10, 0.035, 0.035), Vector3(0.27 * side, 1.71, -0.235), GOLD, Vector3(0.15, 0.0, 0.5 * side))
	# Короткий плащ.
	_b_box(cloak, Vector3(0.54, 0.62, 0.06), Vector3(0.0, -0.30, 0.0), _shade(0.26))
	_b_box(cloak, Vector3(0.58, 0.08, 0.065), Vector3(0.0, 0.01, 0.0), _shade(0.50))
	_weapon_blade(wr, 0.45, 0.50)
	_weapon_blade(wl, 0.45, 0.50)


static func _build_rin(body: Array, cloak: Array, wr: Array, wl: Array, glow: Array, s: Dictionary) -> void:
	# Красный костюм: панели, тонкая талия, высокий воротник.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.10, 0.16, 0.04), Vector3(0.10 * side, 1.34, 0.15), Color(0.95, 0.34, 0.30))
		_b_box(body, Vector3(0.03, 0.22, 0.035), Vector3(0.16 * side, 1.20, 0.13), _shade(0.30))
	_b_box(body, Vector3(0.26, 0.14, 0.10), Vector3(0.0, 1.58, -0.03), _shade(0.98), Vector3(-0.10, 0.0, 0.0))
	_b_box(body, Vector3(0.30, 0.05, 0.27), Vector3(0.0, 1.05, 0.0), Color(0.96, 0.62, 0.24))
	# Оранжевые волосы: шапка, чёлка, длинные пряди (в плаще — качаются).
	_b_box(body, Vector3(0.25, 0.16, 0.25), Vector3(0.0, 1.80, -0.02), Color(0.97, 0.58, 0.24))
	_b_box(body, Vector3(0.08, 0.08, 0.04), Vector3(0.0, 1.79, 0.135), Color(0.99, 0.66, 0.30))
	_b_box(body, Vector3(0.20, 0.30, 0.08), Vector3(0.0, 1.58, -0.13), Color(0.94, 0.52, 0.21))
	for side in [-1.0, 1.0]:
		_b_cone(body, 0.06, 0.22, Vector3(0.13 * side, 1.80, 0.04), Color(0.96, 0.56, 0.22), Vector3(0.15, 0.0, -0.5 * side), 6)
	_eyes(glow, s, Color(0.55, 0.85, 1.0))
	_b_box(cloak, Vector3(0.15, 0.52, 0.09), Vector3(-0.07, -0.30, -0.01), Color(0.96, 0.55, 0.24))
	_b_box(cloak, Vector3(0.13, 0.44, 0.08), Vector3(0.08, -0.26, -0.02), Color(0.88, 0.46, 0.19))
	# Винтовка справа, пистолет слева.
	_b_box(wr, Vector3(0.055, 0.075, 0.58), Vector3(0.0, -0.02, 0.14), Color(0.30, 0.32, 0.38))
	_b_cyl(wr, 0.016, 0.016, 0.32, Vector3(0.0, 0.01, 0.56), Color(0.16, 0.17, 0.20), Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_box(wr, Vector3(0.05, 0.15, 0.06), Vector3(0.0, -0.11, -0.12), Color(0.22, 0.20, 0.20))
	_b_box(wr, Vector3(0.03, 0.03, 0.22), Vector3(0.0, 0.05, 0.12), Color(0.55, 0.85, 1.0))
	_b_box(wl, Vector3(0.05, 0.12, 0.20), Vector3(0.0, -0.02, 0.07), Color(0.30, 0.32, 0.38))
	_b_box(wl, Vector3(0.04, 0.10, 0.055), Vector3(0.0, -0.13, -0.02), Color(0.20, 0.20, 0.22))
	_b_box(wl, Vector3(0.025, 0.025, 0.12), Vector3(0.0, 0.04, 0.10), Color(0.55, 0.85, 1.0))


static func _build_mira(body: Array, cloak: Array, wr: Array, wr_glow: Array, glow: Array, s: Dictionary) -> void:
	# Слоистые одежды: юбка, пояс, наплечные накидки.
	_b_cyl(body, 0.20, 0.29, 0.34, Vector3(0.0, 0.86, 0.0), _shade(0.52), Vector3.ZERO, 8)
	_b_cyl(body, 0.15, 0.21, 0.18, Vector3(0.0, 1.06, 0.0), _shade(0.42), Vector3.ZERO, 8)
	_b_box(body, Vector3(0.34, 0.06, 0.30), Vector3(0.0, 1.08, 0.0), GOLD)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.10, 0.20, 0.30), Vector3(0.20 * side, 1.24, 0.0), _shade(0.80), Vector3(0.0, 0.0, 0.15 * side))
	# Капюшон и тень лица.
	_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.84, -0.09), _shade(0.58), Vector3(0.18, 0.0, 0.0), 8)
	_b_box(body, Vector3(0.21, 0.13, 0.05), Vector3(0.0, 1.70, 0.10), _shade(0.12))
	_eyes(glow, s, Color(1.0, 0.92, 0.55))
	_b_torus(glow, 0.15, Vector3(0.0, 1.95, 0.0), Color(1.0, 0.90, 0.58), Vector3(1.0, 0.35, 1.0))
	# Плащ с золотой кромкой.
	_b_box(cloak, Vector3(0.58, 0.98, 0.06), Vector3(0.0, -0.49, 0.0), _shade(0.92))
	_b_box(cloak, Vector3(0.60, 0.10, 0.065), Vector3(0.0, -0.02, 0.0), GOLD)
	_b_box(cloak, Vector3(0.44, 0.50, 0.05), Vector3(0.0, -0.34, 0.05), _shade(0.72))
	_weapon_staff(wr, wr_glow)


static func _build_grom(body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array, wr: Array, glow: Array, s: Dictionary) -> void:
	# Чёрная броня с золотыми пластинами, светлые волосы, рогатый шлем.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.16, 0.06, 0.20), Vector3(0.26 * side, 1.50, 0.0), GOLD)
		_b_box(body, Vector3(0.20, 0.20, 0.05), Vector3(0.13 * side, 1.33, 0.16), GOLD)
		_b_box(body, Vector3(0.14, 0.16, 0.24), Vector3(0.17 * side, 0.86, 0.02), _shade(0.30))
	_b_box(body, Vector3(0.36, 0.08, 0.31), Vector3(0.0, 1.06, 0.0), GOLD)
	_b_box(body, Vector3(0.22, 0.10, 0.22), Vector3(0.0, 1.83, 0.0), Color(0.95, 0.92, 0.80))
	for side in [-1.0, 1.0]:
		_b_cone(body, 0.05, 0.34, Vector3(0.17 * side, 1.90, -0.02), Color(0.93, 0.90, 0.78), Vector3(0.0, 0.0, -0.5 * side), 6)
		_b_cone(body, 0.075, 0.34, Vector3(0.24 * side, 1.78, 0.02), Color(0.92, 0.87, 0.72), Vector3(0.0, 0.0, -0.85 * side), 7)
	_eyes(glow, s, Color(1.0, 0.78, 0.30))
	for br in [arm_up_l, arm_up_r]:
		_b_box(br, Vector3(0.25, 0.13, 0.29), Vector3(0.0, -0.01, 0.0), _shade(0.34))
		_b_box(br, Vector3(0.27, 0.05, 0.30), Vector3(0.0, 0.06, 0.0), GOLD)
	for br in [arm_low_l, arm_low_r]:
		_b_box(br, Vector3(0.16, 0.16, 0.17), Vector3(0.0, -0.15, 0.012), _shade(0.30))
		_b_box(br, Vector3(0.17, 0.04, 0.18), Vector3(0.0, -0.24, 0.012), GOLD)
	# Огромный топор.
	_b_cyl(wr, 0.050, 0.060, 1.02, Vector3(0.0, -0.10, 0.0), Color(0.32, 0.23, 0.16), Vector3.ZERO, 7)
	_b_box(wr, Vector3(0.46, 0.40, 0.08), Vector3(0.0, -0.66, 0.0), Color(0.52, 0.56, 0.62))
	_b_box(wr, Vector3(0.50, 0.42, 0.03), Vector3(0.0, -0.66, 0.048), STEEL)
	_b_cone(wr, 0.10, 0.26, Vector3(0.0, -0.90, 0.0), Color(0.36, 0.32, 0.28), Vector3(PI, 0.0, 0.0), 6)
	_b_box(wr, Vector3(0.10, 0.16, 0.10), Vector3(0.0, -0.88, 0.0), GOLD)


static func _build_ten(body: Array, cloak: Array, wr: Array, wl: Array, glow: Array, s: Dictionary) -> void:
	# Тёмный капюшон, маска, фиолетовые шнуры.
	_b_cone(body, 0.18, 0.34, Vector3(0.0, 1.85, -0.10), _shade(0.30), Vector3(0.20, 0.0, 0.0), 8)
	_b_box(body, Vector3(0.21, 0.14, 0.05), Vector3(0.0, 1.69, 0.10), _shade(0.10))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.03, 0.34, 0.03), Vector3(0.10 * side, 1.34, 0.15), Color(0.60, 0.34, 0.80), Vector3(0.0, 0.0, 0.30 * side))
		_b_box(body, Vector3(0.06, 0.14, 0.20), Vector3(0.22 * side, 1.48, 0.0), _shade(0.22))
	_b_box(body, Vector3(0.30, 0.04, 0.28), Vector3(0.0, 1.06, 0.0), Color(0.56, 0.30, 0.76))
	_eyes(glow, s, Color(0.70, 0.50, 1.0))
	# Рваный длинный плащ.
	_b_box(cloak, Vector3(0.60, 1.08, 0.06), Vector3(0.0, -0.54, 0.0), _shade(0.22))
	_b_box(cloak, Vector3(0.44, 0.86, 0.05), Vector3(0.0, -0.45, 0.05), _shade(0.32))
	_b_box(cloak, Vector3(0.12, 0.26, 0.055), Vector3(-0.26, -1.02, 0.0), Color(0.56, 0.30, 0.76), Vector3(0.0, 0.0, 0.14))
	_b_box(cloak, Vector3(0.10, 0.20, 0.055), Vector3(0.28, -0.98, 0.0), Color(0.56, 0.30, 0.76), Vector3(0.0, 0.0, -0.12))
	_weapon_blade(wr, 0.40, 0.52)
	_weapon_blade(wl, 0.40, 0.52)


static func _build_varg(body: Array, arm_low_l: Array, cloak: Array, wr: Array, glow: Array, s: Dictionary) -> void:
	# Чёрная железная броня, заклёпки, шрам/повязка, механическое предплечье.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.20, 0.22, 0.06), Vector3(0.13 * side, 1.34, 0.16), _shade(0.24), Vector3(0.0, 0.0, 0.10 * side))
		_b_box(body, Vector3(0.05, 0.30, 0.05), Vector3(0.20 * side, 1.22, 0.14), _shade(0.18))
		for i in 2:
			_b_sphere(body, 0.014, Vector3(0.09 * side + 0.05 * float(i), 1.45, 0.19), STEEL, 5)
	_b_box(body, Vector3(0.36, 0.06, 0.30), Vector3(0.0, 1.06, 0.0), _shade(0.20))
	# Тёмные волосы и один глаз (правый закрыт повязкой).
	_b_box(body, Vector3(0.24, 0.12, 0.24), Vector3(0.0, 1.81, -0.03), _shade(0.18))
	for i in 4:
		_b_cone(body, 0.045, 0.20, Vector3(-0.09 + 0.06 * float(i), 1.88, -0.05), _shade(0.22), Vector3(-0.25, 0.0, 0.18 * float(i - 2)), 5)
	_b_box(body, Vector3(0.14, 0.05, 0.04), Vector3(0.055, 1.73, 0.135), _shade(0.06), Vector3(0.0, 0.0, 0.20))
	_eyes(glow, s, Color(1.0, 0.62, 0.30), true)
	# Гигантский двуручный меч за спиной: длиннее роста.
	_b_box(body, Vector3(0.10, 1.86, 0.05), Vector3(-0.17, 1.42, -0.27), _shade(0.40), Vector3(0.10, 0.0, 0.26))
	_b_box(body, Vector3(0.16, 1.80, 0.02), Vector3(-0.19, 1.42, -0.30), _shade(0.58), Vector3(0.10, 0.0, 0.26))
	_b_box(body, Vector3(0.40, 0.07, 0.08), Vector3(-0.40, 1.97, -0.25), _shade(0.62), Vector3(0.10, 0.0, 0.26))
	_b_cyl(body, 0.032, 0.038, 0.42, Vector3(0.02, 0.42, -0.30), Color(0.18, 0.15, 0.14), Vector3(0.10, 0.0, 0.26), 6)
	# Механическое левое предплечье: сегменты и заклёпки (двигается с ElbowL).
	_b_box(arm_low_l, Vector3(0.15, 0.20, 0.16), Vector3(0.0, -0.14, 0.02), _shade(0.44))
	for i in 3:
		_b_cyl(arm_low_l, 0.078, 0.078, 0.032, Vector3(0.0, -0.02 - 0.07 * float(i), 0.02), _shade(0.26), Vector3.ZERO, 7)
	for i in 3:
		_b_sphere(arm_low_l, 0.012, Vector3(-0.06 + 0.06 * float(i), -0.22, 0.10), STEEL, 5)
	# Рваный плащ из полос.
	for i in 5:
		var x := -0.20 + 0.10 * float(i)
		var strip := 0.55 + 0.14 * float(i % 3)
		_b_box(cloak, Vector3(0.13, strip, 0.05), Vector3(x, -0.36 - strip * 0.5, 0.0), _shade(0.24 + 0.03 * float(i)), Vector3(0.0, 0.0, 0.04 * float(i - 2)))
	# В руке — тяжёлый меч, наклонённый вперёд, чтобы не резать землю (гигант — за спиной).
	_weapon_blade(wr, 0.55, 0.85)


static func _build_tkach(body: Array, arm_low_l: Array, arm_low_r: Array, wr: Array, glow: Array, s: Dictionary) -> void:
	# Ткач: красно-синий костюм, паутинный узор вершинными цветами, белые линзы.
	var red := Color(0.88, 0.22, 0.20)
	var blue := Color(0.20, 0.32, 0.72)
	var ink := Color(0.09, 0.11, 0.20)
	# Красно-синие панели костюма.
	_b_box(body, Vector3(0.42, 0.34, 0.05), Vector3(0.0, 1.33, 0.16), red)
	_b_box(body, Vector3(0.20, 0.34, 0.27), Vector3(0.0, 1.33, 0.0), red)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.13, 0.38, 0.29), Vector3(0.20 * side, 1.27, 0.0), blue)
		_b_box(body, Vector3(0.16, 0.22, 0.24), Vector3(0.17 * side, 0.94, 0.01), blue)
	# Паутина: вертикали, горизонтали, диагонали (только вершинный цвет).
	for i in 3:
		_b_box(body, Vector3(0.008, 0.30, 0.015), Vector3(-0.11 + 0.11 * float(i), 1.33, 0.190), ink)
	for i in 2:
		_b_box(body, Vector3(0.34, 0.008, 0.015), Vector3(0.0, 1.24 + 0.17 * float(i), 0.190), ink)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.008, 0.24, 0.015), Vector3(0.10 * side, 1.34, 0.190), ink, Vector3(0.0, 0.0, 0.70 * side))
	# Маска и паутина на голове.
	_b_box(body, Vector3(0.245, 0.15, 0.245), Vector3(0.0, 1.80, -0.01), red)
	for i in 2:
		_b_box(body, Vector3(0.19, 0.007, 0.012), Vector3(0.0, 1.74 + 0.05 * float(i), 0.130), ink)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.007, 0.09, 0.012), Vector3(0.055 * side, 1.76, 0.130), ink)
		# Чёрные оправы больших линз.
		_b_box(body, Vector3(0.105, 0.078, 0.025), Vector3(0.058 * side, 1.715, 0.130), ink, Vector3(0.0, 0.0, 0.18 * side))
		_b_sphere(glow, 0.034, Vector3(0.058 * side, 1.715, 0.148), Color(0.95, 0.97, 1.0), 7)
	# Эмблема-паук на груди.
	_b_sphere(body, 0.022, Vector3(0.0, 1.34, 0.196), ink, 6)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.007, 0.09, 0.012), Vector3(0.035 * side, 1.34, 0.196), ink, Vector3(0.0, 0.0, 0.9 * side))
		_b_box(body, Vector3(0.007, 0.07, 0.012), Vector3(0.030 * side, 1.31, 0.196), ink, Vector3(0.0, 0.0, -0.9 * side))
	# Веб-шутеры на запястьях.
	for br in [arm_low_l, arm_low_r]:
		_b_box(br, Vector3(0.10, 0.07, 0.11), Vector3(0.0, -0.25, 0.03), _shade(0.58))
		_b_box(br, Vector3(0.04, 0.04, 0.08), Vector3(0.0, -0.29, 0.09), _shade(0.78))
		_b_cyl(br, 0.020, 0.020, 0.05, Vector3(0.0, -0.30, 0.13), Color(0.55, 0.80, 1.0), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_weapon_web_whip(wr)


static func _build_bagram(body: Array, arm_low_l: Array, arm_low_r: Array, cloak: Array, wr: Array, glow: Array, s: Dictionary) -> void:
	# Багряный: бледный аристократ, бордовый камзол с золотом, светлые волосы, клыки.
	var burgundy := Color(0.62, 0.14, 0.22)
	var burgundy_dark := Color(0.38, 0.08, 0.14)
	var gold := Color(0.95, 0.78, 0.30)
	# Камзол: бордовые плиты, золотые лацканы и пуговицы.
	_b_box(body, Vector3(0.46, 0.36, 0.32), Vector3(0.0, 1.30, 0.0), burgundy)
	_b_box(body, Vector3(0.40, 0.18, 0.05), Vector3(0.0, 1.32, 0.17), burgundy_dark)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.07, 0.30, 0.05), Vector3(0.12 * side, 1.34, 0.175), gold, Vector3(0.0, 0.0, 0.18 * side))
		_b_box(body, Vector3(0.16, 0.06, 0.28), Vector3(0.30 * side, 1.49, 0.0), gold, Vector3(0.0, 0.0, 0.22 * side))
		# Кровавые шипы на плечах.
		_b_cone(body, 0.028, 0.18, Vector3(0.30 * side, 1.55, 0.0), Color(0.72, 0.10, 0.14), Vector3(0.0, 0.0, -0.45 * side), 5)
	for i in 3:
		_b_sphere(body, 0.014, Vector3(0.0, 1.18 + 0.08 * float(i), 0.186), gold, 5)
	_b_box(body, Vector3(0.36, 0.08, 0.30), Vector3(0.0, 1.06, 0.0), burgundy_dark)
	# Высокий воротник.
	_b_box(body, Vector3(0.30, 0.14, 0.08), Vector3(0.0, 1.61, -0.07), burgundy, Vector3(-0.12, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.06, 0.20, 0.10), Vector3(0.13 * side, 1.59, -0.02), burgundy, Vector3(0.0, 0.0, -0.22 * side))
	# Золотые волосы: гладкая шапка и пряди назад.
	_b_box(body, Vector3(0.25, 0.14, 0.25), Vector3(0.0, 1.82, -0.02), gold)
	for i in 3:
		_b_cone(body, 0.045, 0.26, Vector3(-0.08 + 0.08 * float(i), 1.86, -0.10), gold, Vector3(2.45, 0.0, 0.12 * float(i - 1)), 6)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.18, 0.08), Vector3(0.13 * side, 1.76, 0.02), gold, Vector3(0.0, 0.0, -0.18 * side))
	# Жёлтые глаза и клыки (лицо не рисуем).
	_eyes(glow, s, Color(1.0, 0.85, 0.22))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.016, 0.045, 0.02), Vector3(0.024 * side, 1.625, 0.135), Color(0.96, 0.95, 0.90))
	_b_sphere(glow, 0.018, Vector3(0.0, 1.51, 0.165), Color(0.95, 0.16, 0.18), 6)
	# Тонкие длинные пальцы.
	for br in [arm_low_l, arm_low_r]:
		for i in 3:
			_b_box(br, Vector3(0.013, 0.09, 0.013), Vector3(-0.022 + 0.022 * float(i), -0.375, 0.028), Color(0.94, 0.92, 0.90))
	# Короткий бордовый плащ с золотой кромкой.
	_b_box(cloak, Vector3(0.56, 0.82, 0.06), Vector3(0.0, -0.38, 0.0), burgundy)
	_b_box(cloak, Vector3(0.58, 0.07, 0.065), Vector3(0.0, 0.01, 0.0), gold)
	_b_box(cloak, Vector3(0.40, 0.66, 0.05), Vector3(0.0, -0.32, 0.05), burgundy_dark)
	_weapon_claw(wr)


static func _build_zvezdny(body: Array, arm_up_l: Array, arm_up_r: Array, wr: Array, glow: Array, s: Dictionary) -> void:
	# Звёздный: тёмный камзол, фуражка с козырьком, цепь, за спиной — призрачный стенд.
	var cloth := Color(0.22, 0.24, 0.30)
	var gold := Color(0.95, 0.78, 0.30)
	var violet := Color(0.60, 0.40, 1.0, 0.42)
	var gold_ghost := Color(1.0, 0.80, 0.30, 0.52)
	# Камзол и цепь на вороте.
	_b_box(body, Vector3(0.46, 0.38, 0.31), Vector3(0.0, 1.30, 0.0), cloth)
	_b_box(body, Vector3(0.42, 0.16, 0.05), Vector3(0.0, 1.38, 0.17), Color(0.30, 0.32, 0.38))
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.06, 0.22, 0.05), Vector3(0.13 * side, 1.36, 0.18), gold, Vector3(0.0, 0.0, 0.20 * side))
	for i in 5:
		_b_sphere(body, 0.014, Vector3(-0.12 + 0.06 * float(i), 1.47 - 0.01 * float(abs(i - 2)), 0.210), gold, 5)
	# Фуражка с козырьком и золотой лентой.
	_b_box(body, Vector3(0.245, 0.12, 0.245), Vector3(0.0, 1.80, -0.01), cloth)
	_b_box(body, Vector3(0.255, 0.035, 0.255), Vector3(0.0, 1.755, -0.01), gold)
	_b_box(body, Vector3(0.27, 0.035, 0.13), Vector3(0.0, 1.755, 0.10), Color(0.16, 0.17, 0.21), Vector3(-0.18, 0.0, 0.0))
	_eyes(glow, s, Color(0.58, 0.78, 1.0))
	# Мощные плечи.
	for br in [arm_up_l, arm_up_r]:
		_b_box(br, Vector3(0.20, 0.10, 0.26), Vector3(0.0, 0.0, 0.0), cloth)
		_b_box(br, Vector3(0.21, 0.035, 0.27), Vector3(0.0, 0.055, 0.0), gold)
	# Призрачный стенд за спиной: полупрозрачный emissive-силуэт.
	_b_box(glow, Vector3(0.66, 0.72, 0.16), Vector3(0.0, 1.48, -0.38), violet)
	_b_box(glow, Vector3(0.34, 0.12, 0.05), Vector3(0.0, 1.58, -0.29), gold_ghost)
	_b_sphere(glow, 0.17, Vector3(0.0, 2.02, -0.38), violet, 8)
	_b_box(glow, Vector3(0.20, 0.045, 0.05), Vector3(0.0, 2.03, -0.28), gold_ghost)
	for side in [-1.0, 1.0]:
		_b_sphere(glow, 0.115, Vector3(0.40 * side, 1.76, -0.38), violet, 7)
		_b_box(glow, Vector3(0.13, 0.34, 0.13), Vector3(0.44 * side, 1.52, -0.38), violet)
		_b_box(glow, Vector3(0.25, 0.22, 0.24), Vector3(0.46 * side, 1.22, -0.40), violet)
		_b_box(glow, Vector3(0.23, 0.06, 0.06), Vector3(0.46 * side, 1.20, -0.27), gold_ghost)
	# Кулак-накладка в правой руке (стенд бьёт вместе с ним).
	_b_box(wr, Vector3(0.19, 0.17, 0.20), Vector3(0.0, -0.02, 0.04), Color(0.52, 0.36, 0.92))
	_b_box(wr, Vector3(0.20, 0.05, 0.21), Vector3(0.0, 0.05, 0.04), gold)


static func _build_assassin(body: Array, arm_low_l: Array, arm_low_r: Array, cloak: Array, wr: Array, wl: Array, glow: Array, s: Dictionary) -> void:
	# Ассасин: белая роба с красным, капюшон, ремни, скрытые клинки на обоих запястьях.
	var white := Color(0.92, 0.92, 0.88)
	var red := Color(0.78, 0.18, 0.18)
	var leather := Color(0.35, 0.26, 0.18)
	# Роба и красный кушак.
	_b_box(body, Vector3(0.46, 0.36, 0.29), Vector3(0.0, 1.30, 0.0), white)
	_b_box(body, Vector3(0.30, 0.30, 0.05), Vector3(0.0, 1.32, 0.16), Color(0.86, 0.86, 0.82))
	_b_box(body, Vector3(0.38, 0.08, 0.30), Vector3(0.0, 1.05, 0.0), red)
	_b_box(body, Vector3(0.20, 0.11, 0.05), Vector3(-0.10, 1.05, 0.16), red, Vector3(0.0, 0.0, 0.25))
	# Кожаная упряжь и сумки.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.055, 0.32, 0.05), Vector3(0.12 * side, 1.30, 0.18), leather, Vector3(0.0, 0.0, 0.48 * side))
		_b_box(body, Vector3(0.14, 0.15, 0.10), Vector3(0.20 * side, 0.94, 0.07), leather)
	_b_box(body, Vector3(0.36, 0.05, 0.29), Vector3(0.0, 0.99, 0.0), leather)
	# Белый капюшон, тень лица, красная подкладка.
	_b_cone(body, 0.20, 0.38, Vector3(0.0, 1.86, -0.10), white, Vector3(0.18, 0.0, 0.0), 8)
	_b_box(body, Vector3(0.22, 0.14, 0.05), Vector3(0.0, 1.69, 0.10), _shade(0.08))
	_b_box(body, Vector3(0.23, 0.04, 0.055), Vector3(0.0, 1.63, 0.105), red)
	_eyes(glow, s, Color(0.80, 0.90, 1.0))
	# Наручи со скрытыми клинками в запястьях.
	for br in [arm_low_l, arm_low_r]:
		_b_box(br, Vector3(0.12, 0.13, 0.14), Vector3(0.0, -0.23, 0.02), leather)
		_b_box(br, Vector3(0.05, 0.05, 0.05), Vector3(0.0, -0.27, 0.08), _shade(0.62))
	# Короткий плащ с красной подкладкой (асимметричный).
	_b_box(cloak, Vector3(0.42, 0.62, 0.06), Vector3(-0.10, -0.32, 0.0), white, Vector3(0.0, 0.0, 0.06))
	_b_box(cloak, Vector3(0.38, 0.54, 0.04), Vector3(-0.10, -0.30, 0.045), red, Vector3(0.0, 0.0, 0.06))
	_b_box(cloak, Vector3(0.40, 0.07, 0.065), Vector3(-0.10, -0.02, 0.0), leather)
	_weapon_hidden_blade(wr)
	_weapon_hidden_blade(wl)


static func _build_lis(body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array, leg_up: Array, leg_low: Array, wr: Array, wr_glow: Array, glow: Array, s: Dictionary) -> void:
	# Лис: оранжево-чёрный ниндзя, светлые вихры, повязка, кунаи, энергетический шар.
	var orange := Color(0.95, 0.52, 0.16)
	var black := _shade(0.16)
	var hair := Color(0.98, 0.86, 0.46)
	var energy := Color(0.45, 0.85, 1.0)
	# Оранжевая куртка с чёрными панелями и молнией.
	_b_box(body, Vector3(0.44, 0.38, 0.30), Vector3(0.0, 1.30, 0.0), orange)
	_b_box(body, Vector3(0.42, 0.10, 0.05), Vector3(0.0, 1.40, 0.17), black)
	_b_box(body, Vector3(0.04, 0.36, 0.05), Vector3(0.0, 1.30, 0.18), black)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.14, 0.16, 0.28), Vector3(0.18 * side, 1.45, -0.01), black)
		_b_box(body, Vector3(0.13, 0.14, 0.25), Vector3(0.18 * side, 0.94, 0.01), black)
	_b_box(body, Vector3(0.34, 0.06, 0.29), Vector3(0.0, 1.03, 0.0), Color(0.38, 0.40, 0.46))
	# Светлые торчащие волосы и повязка на лбу.
	_b_box(body, Vector3(0.24, 0.13, 0.24), Vector3(0.0, 1.81, -0.02), hair)
	for i in 5:
		_b_cone(body, 0.040, 0.25 + 0.04 * float(i % 3), Vector3(-0.11 + 0.055 * float(i), 1.89, -0.04 + 0.02 * float(i % 2)), hair, Vector3(-0.20, 0.0, -0.55 + 0.28 * float(i)), 5)
	_b_box(body, Vector3(0.255, 0.045, 0.245), Vector3(0.0, 1.765, -0.01), Color(0.42, 0.48, 0.56))
	_b_box(body, Vector3(0.10, 0.075, 0.02), Vector3(0.0, 1.765, 0.128), Color(0.68, 0.70, 0.66))
	_eyes(glow, s, Color(0.55, 0.85, 1.0))
	# Чёрные штаны и оранжевые полосы на ногах.
	_b_box(leg_up, Vector3(0.17, 0.24, 0.17), Vector3(0.0, -0.18, 0.0), black)
	_b_box(leg_up, Vector3(0.02, 0.22, 0.10), Vector3(0.0, -0.17, 0.075), orange)
	_b_box(leg_low, Vector3(0.14, 0.28, 0.14), Vector3(0.0, -0.18, 0.005), black)
	_b_box(leg_low, Vector3(0.04, 0.17, 0.02), Vector3(0.0, -0.15, 0.075), orange)
	_b_box(leg_low, Vector3(0.13, 0.05, 0.13), Vector3(0.0, -0.34, 0.01), _shade(0.30))
	# Чёрные обмотки и наплечники.
	for br in [arm_up_l, arm_up_r]:
		_b_box(br, Vector3(0.14, 0.07, 0.145), Vector3(0.0, -0.20, 0.01), black)
	for br in [arm_low_l, arm_low_r]:
		_b_box(br, Vector3(0.12, 0.06, 0.125), Vector3(0.0, -0.26, 0.02), black)
		_b_box(br, Vector3(0.035, 0.16, 0.02), Vector3(0.0, -0.14, 0.075), orange)
	# Сумка с кунаями на поясе.
	_b_box(body, Vector3(0.14, 0.14, 0.10), Vector3(0.20, 0.93, 0.06), black)
	for i in 3:
		_b_cyl(body, 0.008, 0.008, 0.10, Vector3(0.16 + 0.035 * float(i), 1.03, 0.07), Color(0.62, 0.64, 0.68), Vector3(0.0, 0.0, 0.12 * float(i - 1)), 5)
	# Энергетический шар в правой руке (emissive) + фокус-кольцо на кисти.
	_b_box(wr, Vector3(0.10, 0.06, 0.10), Vector3(0.0, -0.02, 0.04), Color(0.38, 0.40, 0.48))
	_b_torus(wr, 0.055, Vector3(0.0, -0.02, 0.07), Color(0.55, 0.80, 1.0), Vector3(1.0, 0.6, 1.0))
	_b_sphere(wr_glow, 0.085, Vector3(0.0, -0.03, 0.20), energy, 9)
	_b_sphere(wr_glow, 0.050, Vector3(0.0, -0.03, 0.20), Color(0.85, 0.98, 1.0), 8)
	_b_torus(wr_glow, 0.115, Vector3(0.0, -0.03, 0.20), Color(0.50, 0.80, 1.0), Vector3(1.0, 0.45, 1.0))


static func _weapon_blade(batch: Array, tint: float, blade_length: float) -> void:
	_b_cyl(batch, 0.028, 0.032, 0.18, Vector3(0.0, -0.07, 0.0), Color(0.24, 0.20, 0.18), Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.16, 0.035, 0.06), Vector3(0.0, -0.17, 0.0), Color(0.72, 0.62, 0.34))
	_b_box(batch, Vector3(0.058, blade_length, 0.02), Vector3(0.0, -0.20 - blade_length * 0.5, 0.012), Color(0.72 * tint, 0.76 * tint, 0.82 * tint))


static func _weapon_staff(wr: Array, wr_glow: Array) -> void:
	_b_cyl(wr, 0.036, 0.046, 1.50, Vector3(0.0, 0.18, 0.02), Color(0.40, 0.30, 0.22), Vector3.ZERO, 7)
	_b_cyl(wr, 0.048, 0.048, 0.16, Vector3(0.0, 0.52, 0.02), GOLD, Vector3.ZERO, 6)
	_b_cyl(wr, 0.050, 0.050, 0.10, Vector3(0.0, -0.40, 0.02), GOLD, Vector3.ZERO, 6)
	_b_sphere(wr_glow, 0.12, Vector3(0.0, 0.99, 0.02), Color(0.55, 1.0, 0.85), 10)
	_b_torus(wr_glow, 0.19, Vector3(0.0, 0.99, 0.02), Color(0.42, 0.95, 0.78), Vector3(1.0, 0.8, 1.0))


## Веб-плеть Ткача: сегменты белой паутины с крюком на конце.
static func _weapon_web_whip(wr: Array) -> void:
	var web := Color(0.86, 0.93, 1.0)
	_b_cyl(wr, 0.030, 0.034, 0.10, Vector3(0.0, -0.03, 0.02), Color(0.72, 0.78, 0.88), Vector3.ZERO, 6)
	_b_seg(wr, Vector3(0.0, -0.06, 0.02), Vector3(0.0, -0.30, 0.06), 0.024, web)
	_b_seg(wr, Vector3(0.0, -0.30, 0.06), Vector3(0.0, -0.54, 0.14), 0.020, web)
	_b_seg(wr, Vector3(0.0, -0.54, 0.14), Vector3(0.0, -0.72, 0.26), 0.016, web)
	_b_seg(wr, Vector3(0.0, -0.72, 0.26), Vector3(0.0, -0.80, 0.40), 0.013, web)
	for side in [-1.0, 1.0]:
		_b_box(wr, Vector3(0.02, 0.02, 0.13), Vector3(0.035 * side, -0.82, 0.44), web, Vector3(0.25, 0.0, 0.0))


## Когти Багряного: золотая накладка и три кроваво-красных лезвия.
static func _weapon_claw(wr: Array) -> void:
	_b_box(wr, Vector3(0.10, 0.10, 0.12), Vector3(0.0, -0.02, 0.03), Color(0.55, 0.12, 0.16))
	_b_box(wr, Vector3(0.11, 0.035, 0.12), Vector3(0.0, 0.02, 0.03), GOLD)
	for i in 3:
		var x := -0.035 + 0.035 * float(i)
		_b_box(wr, Vector3(0.018, 0.020, 0.34), Vector3(x, -0.02, 0.19), Color(0.78, 0.12, 0.16))
		_b_cone(wr, 0.014, 0.10, Vector3(x, -0.02, 0.40), Color(0.92, 0.40, 0.36), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_b_sphere(wr, 0.016, Vector3(0.0, 0.02, 0.09), GOLD, 5)


## Скрытый клинок Ассасина: наруч-футляр и выдвинутое лезвие вперёд.
static func _weapon_hidden_blade(wr: Array) -> void:
	_b_box(wr, Vector3(0.07, 0.08, 0.15), Vector3(0.0, -0.02, -0.02), Color(0.32, 0.24, 0.17))
	_b_box(wr, Vector3(0.075, 0.025, 0.10), Vector3(0.0, 0.02, 0.0), Color(0.72, 0.16, 0.16))
	_b_box(wr, Vector3(0.026, 0.020, 0.34), Vector3(0.0, -0.03, 0.21), Color(0.78, 0.82, 0.88))
	_b_cone(wr, 0.020, 0.10, Vector3(0.0, -0.03, 0.42), Color(0.86, 0.90, 0.94), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_b_box(wr, Vector3(0.03, 0.02, 0.05), Vector3(0.0, -0.03, 0.06), GOLD)


# ---------------------------------------------------------------- крипы

static func build_minion(visual_root: Node3D, base_color: Color, tier: float) -> Node3D:
	if visual_root == null:
		return null
	# 3 читаемых варианта по tier: обычный, ветеран (2+), элита (3.5+).
	# Геометрия каждого варианта — один меш: draw calls не растут.
	var key := "minion"
	if tier >= 3.5:
		key = "minion_elite"
	elif tier >= 2.0:
		key = "minion_vet"
	if not _creep_cache.has(key):
		var body := _batch()
		_minion_body(body, key)
		_creep_cache[key] = _commit(body)

	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	var pivot := _pivot(root, "BodyPivot", Vector3(0.0, 0.45, 0.0))
	_mesh_node(pivot, "Body", _creep_cache[key], Vector3(0.0, -0.45, 0.0), tint_material(base_color, true))
	return root


## Маленький каменный гуманоид: короткие ноги с коленями, широкий торс,
## тёмные суставы, оружие в правой руке. Всё в одном меше.
static func _minion_body(body: Array, key: String) -> void:
	var vet := key != "minion"
	var elite := key == "minion_elite"
	# Ноги и стопы.
	for side in [-1.0, 1.0]:
		var x: float = 0.085 * float(side)
		_b_box(body, Vector3(0.09, 0.20, 0.11), Vector3(x, 0.20, 0.0), _shade(0.52))
		_b_sphere(body, 0.045, Vector3(x, 0.31, 0.01), JOINT, 6)
		_b_box(body, Vector3(0.10, 0.06, 0.15), Vector3(x, 0.045, 0.04), _shade(0.40))
	# Таз, торс, нагрудная плита.
	_b_box(body, Vector3(0.30, 0.14, 0.22), Vector3(0.0, 0.38, 0.0), _shade(0.46))
	_b_box(body, Vector3(0.34, 0.26, 0.24), Vector3(0.0, 0.54, 0.0), _shade(0.90))
	_b_box(body, Vector3(0.30, 0.08, 0.25), Vector3(0.0, 0.44, 0.0), _shade(0.28))
	_b_box(body, Vector3(0.22, 0.16, 0.04), Vector3(0.0, 0.56, 0.13), _shade(1.0))
	# Плечи, локти, кисти.
	for side in [-1.0, 1.0]:
		var x: float = 0.20 * float(side)
		_b_sphere(body, 0.050, Vector3(x, 0.63, 0.0), JOINT, 6)
		_b_cyl(body, 0.038, 0.045, 0.16, Vector3(x, 0.55, 0.0), _shade(0.62), Vector3.ZERO, 6)
		_b_sphere(body, 0.040, Vector3(x, 0.46, 0.01), JOINT, 6)
		_b_box(body, Vector3(0.06, 0.10, 0.07), Vector3(x, 0.40, 0.015), _shade(0.52))
	# Шея и голова (≈1/6 высоты, крупнее ради читаемости).
	_b_cyl(body, 0.055, 0.070, 0.06, Vector3(0.0, 0.69, 0.0), JOINT, Vector3.ZERO, 6)
	_b_sphere(body, 0.10, Vector3(0.0, 0.78, 0.0), _shade(0.95), 8)
	_b_box(body, Vector3(0.15, 0.05, 0.13), Vector3(0.0, 0.72, 0.02), _shade(0.55))
	# Глаза-точки.
	for side in [-1.0, 1.0]:
		_b_sphere(body, 0.018, Vector3(0.042 * side, 0.79, 0.093), Color(0.55, 0.90, 1.0), 5)
	# Плиты/мох/рога по tier.
	if vet:
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.13, 0.08, 0.20), Vector3(0.20 * side, 0.665, 0.0), _shade(0.34))
		_b_box(body, Vector3(0.10, 0.04, 0.10), Vector3(-0.11, 0.63, 0.10), MOSS)
	if elite:
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.045, 0.18, Vector3(0.09 * side, 0.90, 0.0), _shade(0.90), Vector3(0.0, 0.0, 0.35 * side), 5)
		_b_box(body, Vector3(0.34, 0.05, 0.26), Vector3(0.0, 0.68, 0.0), _shade(0.50))
		_b_box(body, Vector3(0.12, 0.14, 0.03), Vector3(0.0, 0.78, 0.103), _shade(0.20))
		_b_box(body, Vector3(0.12, 0.04, 0.09), Vector3(0.13, 0.50, 0.11), MOSS_LIGHT)
	# Оружие в правой руке: древко + клинок (элита — тяжёлый тесак).
	_b_cyl(body, 0.020, 0.024, 0.34, Vector3(0.24, 0.44, 0.03), Color(0.26, 0.21, 0.18), Vector3.ZERO, 5)
	_b_box(body, Vector3(0.045, 0.30, 0.02), Vector3(0.24, 0.18, 0.055), Color(0.68, 0.74, 0.82))
	if elite:
		_b_box(body, Vector3(0.16, 0.20, 0.03), Vector3(0.24, 0.24, 0.06), Color(0.62, 0.68, 0.76))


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
	var plate_mat: Material = _stone_plate_material(base_color) if (kind == "boss" or kind == "oracle") else body_mat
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
				# Пара каменных плит — общий стиль, силуэт не меняем.
				_b_box(stone, Vector3(0.50, 0.30, 0.14), Vector3(0.55, 1.90, 0.40), _shade(0.90), Vector3(0.0, 0.0, -0.15))
				_b_box(stone, Vector3(0.38, 0.22, 0.14), Vector3(-0.60, 1.42, 0.34), _shade(0.80), Vector3(0.0, 0.0, 0.12))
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

	# Руки и кулаки (пивот в плече), тёмные суставы локтя и запястья.
	for side in [-1.0, 1.0]:
		var arm: Array = arm_l if side < 0.0 else arm_r
		_b_box(arm, Vector3(0.28, 0.82, 0.32), Vector3(0.0, -0.38, 0.0), _shade(0.72))
		_b_sphere(arm, 0.15, Vector3(0.0, -0.42, 0.02), JOINT, 7)
		_b_cyl(arm, 0.14, 0.155, 0.055, Vector3(0.0, -0.70, 0.02), JOINT, Vector3.ZERO, 8)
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
		# Постамент-алтарь: ступени, плиты, контрфорсы.
		_b_cyl(body, 1.12, 1.34, 0.50, Vector3(0.0, 0.25, 0.0), _shade(0.34), Vector3.ZERO, 10)
		_b_cyl(body, 0.94, 1.10, 0.18, Vector3(0.0, 0.58, 0.0), _shade(0.50), Vector3.ZERO, 10)
		_b_box(body, Vector3(1.50, 0.18, 1.50), Vector3(0.0, 0.76, 0.0), _shade(0.62))
		# Обелиск (4 грани) и верхние плиты.
		_b_cyl(body, 0.48, 0.72, 1.62, Vector3(0.0, 1.67, 0.0), _shade(0.86), Vector3.ZERO, 4)
		_b_box(body, Vector3(1.02, 0.16, 1.02), Vector3(0.0, 2.54, 0.0), _shade(0.58))
		_b_box(body, Vector3(1.22, 0.20, 1.22), Vector3(0.0, 2.70, 0.0), _shade(0.72))
		_b_box(body, Vector3(0.94, 0.14, 0.94), Vector3(0.0, 2.86, 0.0), _shade(0.48))
		# Контрфорсы с четырёх сторон + мох у основания.
		for i in 4:
			var a := TAU * float(i) / 4.0
			var px := sin(a) * 0.62
			var pz := cos(a) * 0.62
			_b_box(body, Vector3(0.26, 1.10, 0.22), Vector3(px, 1.30, pz), _shade(0.72), Vector3(0.0, a, 0.0))
			_b_box(body, Vector3(0.30, 0.16, 0.26), Vector3(px, 1.92, pz), _shade(0.90), Vector3(0.0, a, 0.0))
			_b_box(body, Vector3(0.20, 0.10, 0.16), Vector3(px * 1.05, 0.66, pz * 1.05), MOSS, Vector3(0.0, a, 0.0))
			_b_box(body, Vector3(0.10, 0.06, 0.12), Vector3(px * 1.08 + 0.10, 0.72, pz * 1.08), MOSS_LIGHT, Vector3(0.0, a, 0.0))
		# Резные руны и тёмные швы на гранях.
		for i in 3:
			_b_box(body, Vector3(0.06, 0.34, 0.02), Vector3(-0.16 + 0.16 * float(i), 1.70, 0.66 - 0.10 * float(i)), _shade(0.35))
		_b_box(body, Vector3(0.36, 0.06, 0.02), Vector3(0.0, 1.34, 0.74), _shade(0.30))
		_b_box(body, Vector3(0.24, 0.04, 0.04), Vector3(0.0, 2.66, 0.62), _shade(0.86))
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
	_mesh_node(root, "Body", _tower_cache["body"], Vector3.ZERO, _tower_stone_material(body_color))

	var crystal_pivot := _pivot(root, "CrystalPivot", Vector3(0.0, 3.1, 0.0))
	_mesh_node(crystal_pivot, "Crystal", _tower_cache["crystal"], Vector3.ZERO, glow_material(body_color.lightened(0.45)), false)

	var orbit := _pivot(root, "Orbit", Vector3(0.0, 2.35, 0.0))
	_mesh_node(orbit, "OrbitMesh", _tower_cache["orbit"], Vector3.ZERO, glow_material(body_color.darkened(0.05)), false)
