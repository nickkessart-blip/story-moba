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
# Мох на камне: в вершинном цвете поверх stone-материала тёмный мох читается
# дырой, поэтому для пятен сверху берём более светлый зелёный.
const MOSS_BRIGHT := Color(0.50, 0.66, 0.34)
const GLOW_CYAN := Color(0.56, 0.92, 1.0)
const GLOW_CORE := Color(0.82, 0.98, 1.0)
# Страж: угли в трещинах; Оракул: фиолетовые руны.
const BOSS_EMBER := Color(1.0, 0.55, 0.18)
const RUNE_VIOLET := Color(0.80, 0.50, 1.0)
const RUNE_GLYPH := Color(0.56, 0.24, 0.94)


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

## Параметры текстур скинов: strength текстуры, tex_scale, rim.
## Один материал на цвет+kind, создаётся только при сборке/смене скина.
const SKIN_KIND_PARAMS := {
	"paint": [0.35, 0.60, 0.20],
	"stone": [0.90, 0.18, 0.30],
	"gold": [0.45, 0.85, 0.26],
	"obsidian": [0.55, 0.50, 0.22],
	"ivory": [0.32, 0.62, 0.20],
	"ember": [0.60, 0.70, 0.28],
	"jade": [0.35, 0.55, 0.24],
	"frost": [0.40, 0.60, 0.30],
}


## Текстура скина есть в assets/textures/skins? Иначе честный фолбэк на cel_paint.
static func _skin_texture_kind(kind: String) -> String:
	if kind == "paint" or kind == "stone":
		return kind
	if ResourceLoader.exists("res://assets/textures/skins/skin_%s.png" % kind):
		return kind
	return "paint"


## Материал тела: handpainted текстура + вершинные цвета как относительные тени.
## skin_kind: paint | stone | gold | obsidian | ivory | ember | jade | frost.
static func tint_material(color: Color, per_vertex := false, skin_kind := "paint") -> Material:
	var key := "%s|%s|%s" % [color.to_html(), str(per_vertex), skin_kind]
	if _tint_mats.has(key):
		return _tint_mats[key]
	var params: Array = SKIN_KIND_PARAMS.get(skin_kind, SKIN_KIND_PARAMS["paint"])
	var tex_kind := _skin_texture_kind(skin_kind)
	var m := Cel.material(tex_kind, color, float(params[0]), float(params[1]), true, 3.0, float(params[2]))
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


## Тёмный камень Стража: теплее и светлее серых плит, сильный rim — иначе
## на тёмной арене босс читается чёрным силуэтом.
static func _boss_stone_material(color: Color) -> Material:
	var tint := color.lerp(Color(0.60, 0.58, 0.56), 0.55)
	tint = Color(tint.r * 2.05, tint.g * 2.0, tint.b * 1.95)
	return Cel.material("stone", tint, 0.86, 0.44, true, 3.0, 0.36)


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


## Дешёвое кольцо для героев: 10×4 сегментов = 80 tri вместо 384 у TorusMesh.
## Форма та же (обод), но гранёная — под low-poly стиль и бюджет оружия.
static func _ring_mesh(radius: float, tube: float, segments := 10, sides := 4) -> ArrayMesh:
	var key := "ring:%.3f:%.3f:%d:%d" % [radius, tube, segments, sides]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var seg := maxi(segments, 3)
	var sid := maxi(sides, 3)
	for i in seg:
		var a0 := TAU * float(i) / float(seg)
		var a1 := TAU * float(i + 1) / float(seg)
		for j in sid:
			var b0 := TAU * float(j) / float(sid)
			var b1 := TAU * float(j + 1) / float(sid)
			var quad := PackedVector3Array([
				_ring_point(a0, b0, radius, tube), _ring_point(a1, b0, radius, tube),
				_ring_point(a1, b1, radius, tube), _ring_point(a0, b1, radius, tube),
			])
			var am := (a0 + a1) * 0.5
			var bm := (b0 + b1) * 0.5
			var outward := Vector3(cos(am) * cos(bm), sin(bm), sin(am) * cos(bm))
			_push_face(verts, normals, indices, quad, outward)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache[key] = m
	return m


static func _ring_point(a: float, b: float, radius: float, tube: float) -> Vector3:
	var ca := cos(a)
	var sa := sin(a)
	var cb := cos(b)
	var sb := sin(b)
	return Vector3(ca * (radius + cb * tube), sb * tube, sa * (radius + cb * tube))


static func _b_ring(batch: Array, radius: float, pos: Vector3, color: Color, scale := Vector3.ONE, tube := 0.02, segments := 10) -> void:
	_add_mesh(batch, _ring_mesh(radius, tube, segments, 4), _tf(pos, Vector3.ZERO, scale), color)


## ---------------------------------------------------------------- фасочные объёмы
#
# Голый BoxMesh на камне читается как «ящик». Фасочный параллелепипед (6 граней +
# 12 рёбер + 8 углов = 44 tri) даёт скат на каждой кромке — этого достаточно,
# чтобы плита читалась как обтёсанный камень, а не как коробка.

static func _bevel_mesh(size: Vector3, bevel: float) -> ArrayMesh:
	var key := "bev:%.3f:%.3f:%.3f:%.3f" % [size.x, size.y, size.z, bevel]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var hv := [size.x * 0.5, size.y * 0.5, size.z * 0.5]
	var bv := clampf(bevel, 0.004, minf(hv[0], minf(hv[1], hv[2])) * 0.85)
	var av := [hv[0] - bv, hv[1] - bv, hv[2] - bv]
	var faces: Array = []
	# 6 аксиальных граней.
	for axis in 3:
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		for sgn in [-1.0, 1.0]:
			var quad := PackedVector3Array()
			for uv in [Vector2(-1.0, -1.0), Vector2(-1.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, -1.0)]:
				var c := [0.0, 0.0, 0.0]
				c[axis] = hv[axis] * sgn
				c[u] = av[u] * uv.x
				c[v] = av[v] * uv.y
				quad.append(Vector3(c[0], c[1], c[2]))
			var nc := [0.0, 0.0, 0.0]
			nc[axis] = sgn
			faces.append([quad, Vector3(nc[0], nc[1], nc[2])])
	# 12 рёберных фасок.
	for i in 3:
		for j in range(i + 1, 3):
			var k := 3 - i - j
			for si in [-1.0, 1.0]:
				for sj in [-1.0, 1.0]:
					var quad := PackedVector3Array()
					for sk in [-1.0, 1.0]:
						var c1 := [0.0, 0.0, 0.0]
						c1[i] = hv[i] * si
						c1[j] = av[j] * sj
						c1[k] = av[k] * sk
						quad.append(Vector3(c1[0], c1[1], c1[2]))
					for sk2 in [1.0, -1.0]:
						var c2 := [0.0, 0.0, 0.0]
						c2[i] = av[i] * si
						c2[j] = hv[j] * sj
						c2[k] = av[k] * sk2
						quad.append(Vector3(c2[0], c2[1], c2[2]))
					var nc := [0.0, 0.0, 0.0]
					nc[i] = si
					nc[j] = sj
					faces.append([quad, Vector3(nc[0], nc[1], nc[2])])
	# 8 угловых треугольников.
	for si in [-1.0, 1.0]:
		for sj in [-1.0, 1.0]:
			for sk in [-1.0, 1.0]:
				var tri := PackedVector3Array([
					Vector3(hv[0] * si, av[1] * sj, av[2] * sk),
					Vector3(av[0] * si, hv[1] * sj, av[2] * sk),
					Vector3(av[0] * si, av[1] * sj, hv[2] * sk),
				])
				faces.append([tri, Vector3(si, sj, sk).normalized()])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	for f in faces:
		var poly: PackedVector3Array = f[0]
		var nrm: Vector3 = f[1]
		# Godot считает лицевыми треугольники с часовой намоткой (нормаль кросс-продукта
		# смотрит внутрь), поэтому разворачиваем те, у кого кросс смотрит наружу.
		if (poly[1] - poly[0]).cross(poly[2] - poly[0]).dot(nrm) > 0.0:
			poly.reverse()
		var base := verts.size()
		for p in poly:
			verts.append(p)
			normals.append(nrm)
		for t in range(1, poly.size() - 1):
			indices.append(base)
			indices.append(base + t)
			indices.append(base + t + 1)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache[key] = m
	return m


static func _b_bevel(batch: Array, size: Vector3, pos: Vector3, color: Color, bevel := 0.05, rot := Vector3.ZERO) -> void:
	_add_mesh(batch, _bevel_mesh(size, bevel), _tf(pos, rot), color)


## Сужёная фасочная призма: 8-гранное сечение со срезанными углами.
## top/bottom — полные размеры (X, Z), height — по Y. 32 tri: 8 боковых
## квадов + две крышки. Заменяет голый BoxMesh у конечностей: плечо сужается
## к локтю, бедро к колену, и каждая кромка ловит свет отдельной гранью.
static func _prism_mesh(top: Vector2, bottom: Vector2, height: float, chamfer := 0.32) -> ArrayMesh:
	var key := "prism:%.3f:%.3f:%.3f:%.3f:%.3f:%.3f" % [
		top.x, top.y, bottom.x, bottom.y, height, chamfer]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var rings: Array = []
	for level in 2:
		var sz := bottom if level == 0 else top
		var y := -height * 0.5 if level == 0 else height * 0.5
		var hw := maxf(sz.x, 0.002) * 0.5
		var hd := maxf(sz.y, 0.002) * 0.5
		var c := clampf(chamfer, 0.0, 0.48) * minf(hw, hd)
		rings.append(PackedVector3Array([
			Vector3(hw, y, hd - c),
			Vector3(hw - c, y, hd),
			Vector3(-(hw - c), y, hd),
			Vector3(-hw, y, hd - c),
			Vector3(-hw, y, -(hd - c)),
			Vector3(-(hw - c), y, -hd),
			Vector3(hw - c, y, -hd),
			Vector3(hw, y, -(hd - c)),
		]))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var bot: PackedVector3Array = rings[0]
	var cap_top: PackedVector3Array = rings[1]
	for i in 8:
		var j := (i + 1) % 8
		var quad := PackedVector3Array([bot[i], bot[j], cap_top[j], cap_top[i]])
		var mid := (bot[i] + bot[j] + cap_top[i] + cap_top[j]) * 0.25
		_push_face(verts, normals, indices, quad, Vector3(mid.x, 0.0, mid.z))
	var c_bot := Vector3(0.0, -height * 0.5, 0.0)
	var c_top := Vector3(0.0, height * 0.5, 0.0)
	for i in 8:
		var j := (i + 1) % 8
		_push_face(verts, normals, indices, PackedVector3Array([c_bot, bot[i], bot[j]]), Vector3.DOWN)
		_push_face(verts, normals, indices, PackedVector3Array([c_top, cap_top[i], cap_top[j]]), Vector3.UP)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh_cache[key] = m
	return m


## Плоская грань с CW-обходом (Godot): нормаль кросс-продукта смотрит внутрь.
static func _push_face(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array, poly: PackedVector3Array, outward: Vector3) -> void:
	var n := (poly[1] - poly[0]).cross(poly[2] - poly[0])
	if n.dot(outward) > 0.0:
		poly.reverse()
		n = -n
	var nrm := -n.normalized()
	var base := verts.size()
	for p in poly:
		verts.append(p)
		normals.append(nrm)
	for t in range(1, poly.size() - 1):
		indices.append(base)
		indices.append(base + t)
		indices.append(base + t + 1)


static func _b_prism(batch: Array, top: Vector2, bottom: Vector2, height: float, pos: Vector3, color: Color, chamfer := 0.32, rot := Vector3.ZERO) -> void:
	_add_mesh(batch, _prism_mesh(top, bottom, height, chamfer), _tf(pos, rot), color)


## Эллипсоид-валун: сфера с неоднородным масштабом — камень без «гранёного шара».
static func _b_rock(batch: Array, radius: float, pos: Vector3, color: Color, scale_v := Vector3.ONE, rot := Vector3.ZERO, segments := 8) -> void:
	_add_mesh(batch, _sphere(radius, segments), _tf(pos, rot, scale_v), color)


## Кольцо парящих рун из камней: 14–18 боксов (≈180–220 tri) вместо тора на 384 tri.
static func _b_rune_ring(batch: Array, radius: float, y: float, color: Color, tilt := 0.0, count := 14, glyph := 0.08) -> void:
	var tilt_basis := Basis.from_euler(Vector3(tilt, 0.0, tilt * 0.55))
	for i in count:
		var a := TAU * float(i) / float(count)
		var p := tilt_basis * Vector3(cos(a) * radius, 0.0, sin(a) * radius) + Vector3(0.0, y, 0.0)
		var tall := 1.7 if i % 4 == 0 else 1.0
		# Длинная ось камня — по касательной к кольцу, иначе руны торчат радиально.
		var b := Basis.from_euler(Vector3(tilt, -a + PI * 0.5, tilt * 0.55))
		_add_mesh(batch, _box(Vector3(glyph * 2.0, glyph * 1.15 * tall, glyph * 0.5)), Transform3D(b, p), color)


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


## Типизированное чтение цвета палитры скина.
static func _pc(pal: Dictionary, key: String) -> Color:
	var c: Color = pal.get(key, Color.WHITE)
	return c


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


## skin_index: 0 — базовый, 1 — «светлый/парадный», 2 — «тёмный/осадный».
## Скин меняет и геометрию (оружие/детали), поэтому силуэт пересобирается.
static func build_hero(visual_root: Node3D, base_color: Color, hero_id: String, skin_index := 0) -> Node3D:
	if visual_root == null:
		return null
	# CC0-скелетные герои (Quaternius + UAL). Пока только те, для кого
	# собран outfit/atlas/оружие; остальные — старый parts-пайплайн.
	if skin_index == 0 and HeroAvatar.OUTFITS.has(hero_id) and OS.get_environment("CC0_OFF") == "":
		var root := Node3D.new()
		root.name = "Silhouette"
		visual_root.add_child(root)
		var avatar := HeroAvatar.new()
		avatar.name = "HeroAvatar"
		root.add_child(avatar)
		if avatar.build(hero_id):
			return root
		root.queue_free()
	# Пилот нового пайплайна: если для героя собран human-parts .bbmodel с
	# пивотами рига, используем его вместо процедурных мешей.
	if skin_index == 0:
		var parts_path := "res://assets_src/models/heroes/%s_parts.bbmodel" % hero_id
		if FileAccess.file_exists(parts_path):
			var parts := BBModel.load_parts(parts_path)
			if parts != null:
				parts.name = "Silhouette"
				visual_root.add_child(parts)
				return parts
	var meshes := _hero_meshes(hero_id, skin_index)
	var skin_kind := String(meshes.get("skin_kind", "paint"))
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
		_skin_node(body_pivot, "Body", meshes["body"], Vector3(0.0, -HIP_Y, 0.0), base_color, skin_kind)
	if meshes.has("glow"):
		var glow_mat: Material = _glow_alpha_material() if bool(meshes.get("glow_alpha", false)) else _unshaded_material()
		_mesh_node(body_pivot, "Glow", meshes["glow"], Vector3(0.0, -HIP_Y, 0.0), glow_mat, false)

	var cloak_pivot := _pivot(body_pivot, "CloakPivot", Vector3(0.0, 0.52, -0.14))
	if meshes.has("cloak"):
		_skin_node(cloak_pivot, "CloakMesh", meshes["cloak"], Vector3.ZERO, base_color, skin_kind)

	# --- руки: плечо → локоть → кисть/оружие.
	var arm_l := _pivot(body_pivot, "ArmL", Vector3(-shoulder_x, SHOULDER_Y - HIP_Y, 0.0))
	var arm_r := _pivot(body_pivot, "ArmR", Vector3(shoulder_x, SHOULDER_Y - HIP_Y, 0.0))
	arm_l.rotation = arm_l_rot
	arm_r.rotation = arm_r_rot
	if meshes.has("arm_up_l"):
		_skin_node(arm_l, "ArmLUpper", meshes["arm_up_l"], Vector3.ZERO, base_color, skin_kind)
	if meshes.has("arm_up_r"):
		_skin_node(arm_r, "ArmRUpper", meshes["arm_up_r"], Vector3.ZERO, base_color, skin_kind)

	var elbow_l := _pivot(arm_l, "ElbowL", Vector3(0.0, -ELBOW_DROP, 0.0))
	var elbow_r := _pivot(arm_r, "ElbowR", Vector3(0.0, -ELBOW_DROP, 0.0))
	elbow_l.rotation = elbow_l_rot
	elbow_r.rotation = elbow_r_rot
	if meshes.has("arm_low_l"):
		_skin_node(elbow_l, "ArmLLower", meshes["arm_low_l"], Vector3.ZERO, base_color, skin_kind)
	if meshes.has("arm_low_r"):
		_skin_node(elbow_r, "ArmRLower", meshes["arm_low_r"], Vector3.ZERO, base_color, skin_kind)

	# --- ноги: бедро → колено → стопа.
	var leg_l := _pivot(body_pivot, "LegL", Vector3(-hip_x, 0.0, 0.0))
	var leg_r := _pivot(body_pivot, "LegR", Vector3(hip_x, 0.0, 0.0))
	if meshes.has("leg_up"):
		_skin_node(leg_l, "LegLUpper", meshes["leg_up"], Vector3.ZERO, base_color, skin_kind)
		_skin_node(leg_r, "LegRUpper", meshes["leg_up"], Vector3.ZERO, base_color, skin_kind)

	var knee_l := _pivot(leg_l, "KneeL", Vector3(0.0, -KNEE_DROP, 0.01))
	var knee_r := _pivot(leg_r, "KneeR", Vector3(0.0, -KNEE_DROP, 0.01))
	knee_l.rotation = knee_rot
	knee_r.rotation = knee_rot
	if meshes.has("leg_low"):
		_skin_node(knee_l, "LegLLower", meshes["leg_low"], Vector3.ZERO, base_color, skin_kind)
		_skin_node(knee_r, "LegRLower", meshes["leg_low"], Vector3.ZERO, base_color, skin_kind)

	var foot_l := _pivot(knee_l, "FootL", Vector3(0.0, -(ANKLE_DROP - KNEE_DROP), 0.01))
	var foot_r := _pivot(knee_r, "FootR", Vector3(0.0, -(ANKLE_DROP - KNEE_DROP), 0.01))
	if meshes.has("foot_l"):
		_skin_node(foot_l, "FootLMesh", meshes["foot_l"], Vector3.ZERO, base_color, skin_kind)
	if meshes.has("foot_r"):
		_skin_node(foot_r, "FootRMesh", meshes["foot_r"], Vector3.ZERO, base_color, skin_kind)

	# --- оружие: пивот в кисти, ребёнок локтя (идёт за предплечьем).
	var hand := Vector3(0.0, HAND_IN_ELBOW, 0.025)
	if meshes.has("weapon_r"):
		var wr := _pivot(elbow_r, "WeaponR", hand)
		wr.rotation = weapon_r_rot
		_mesh_node(wr, "WeaponRMesh", meshes["weapon_r"], Vector3.ZERO, _abs_material(), false)
		if meshes.has("weapon_r_glow"):
			_mesh_node(wr, "WeaponRGlow", meshes["weapon_r_glow"], Vector3.ZERO, _unshaded_material(), false)
		# Атлас: скины 1/2 используют Blockbench-оружие из assets_src.
		if hero_id == "atlas" and skin_index > 0:
			var wp := "res://assets_src/models/weapons/atlas_greatsword.bbmodel" if skin_index == 1 else "res://assets_src/models/weapons/atlas_maul.bbmodel"
			var bb := BBModel.load_model(wp)
			if bb != null:
				var old_mesh := wr.get_node_or_null("WeaponRMesh")
				if old_mesh != null:
					old_mesh.visible = false
				var old_glow := wr.get_node_or_null("WeaponRGlow")
				if old_glow != null:
					old_glow.visible = false
				bb.scale = Vector3.ONE * (0.653 if skin_index == 1 else 0.605)
				if skin_index == 1:
					# Меч: хват чуть выше навершия, клинок уходит диагональю
					# вверх-вправо-на камеру, мимо наплечника (60 u * 0.653 ≈ 2.45 м).
					bb.position = Vector3(-0.06, -0.17, 0.13)
					bb.rotation = Vector3(deg_to_rad(18.0), 0.0, deg_to_rad(-28.0))
				else:
					# Молот: держим у навершия, голова высоко и сбоку от шлема,
					# а не комком у головы (44.2 u * 0.605 ≈ 1.67 м).
					bb.position = Vector3(0.02, -0.06, 0.18)
					bb.rotation = Vector3(deg_to_rad(24.0), 0.0, deg_to_rad(-26.0))
				wr.add_child(bb)
	if meshes.has("weapon_l"):
		var wl := _pivot(elbow_l, "WeaponL", hand)
		wl.rotation = weapon_l_rot
		_mesh_node(wl, "WeaponLMesh", meshes["weapon_l"], Vector3.ZERO, _abs_material(), false)
	return root


## Меш с материалом скина: при смене скина меняем только материал, не геометрию.
## skin_kind сохраняется в мете узла, чтобы apply_skin не потерял текстуру скина.
static func _skin_node(parent: Node3D, node_name: String, mesh: Mesh, pos: Vector3, base_color: Color, skin_kind := "paint") -> MeshInstance3D:
	var mi := _mesh_node(parent, node_name, mesh, pos, tint_material(base_color, false, skin_kind))
	mi.set_meta("skin", true)
	mi.set_meta("skin_kind", skin_kind)
	return mi


## Смена скина: геометрию не пересобираем, меняем материал всех «кожаных» мешей.
## Тёмный контур inverted-hull для героев/боссов: силуэт читается на тёмной арене.
static func apply_outline(visual_root: Node3D, width := 0.014) -> void:
	if visual_root == null:
		return
	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			var mat := mi.material_override
			if mat is ShaderMaterial:
				mi.material_override = Cel.outlined(mat as ShaderMaterial, Color(0.018, 0.026, 0.042), width)
		for c in n.get_children():
			stack.append(c)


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


## color — тело/плащ, accent — свечение глаз/рун/оружия.
## skin_index зарезервирован: геометрию скина пересобирает build_hero, здесь — цвет/kind.
static func apply_skin(visual_root: Node3D, color: Color, accent := Color.WHITE, skin_index := 0) -> void:
	if visual_root == null:
		return
	var mats: Dictionary = {}
	var stack: Array[Node] = [visual_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if bool(n.get_meta("skin", false)):
				var kind := String(n.get_meta("skin_kind", "paint"))
				if not mats.has(kind):
					mats[kind] = tint_material(color, false, kind)
				mi.material_override = mats[kind]
			elif accent != Color.WHITE and (n.name == "Glow" or String(n.name).ends_with("Glow")):
				mi.material_override = _tint_glow(mi.material_override, accent)
		for c in n.get_children():
			stack.append(c)


static func _hero_spec(hero_id: String, skin_index := 0) -> Dictionary:
	var s := {
		"bulk": 1.0,
		"shoulder_x": 0.30,
		"hip_x": 0.15,
		"head_r": 0.13,
		"head_y": 1.70,
		"plate": 0.90,
		"dark": 0.30,
		"skin": skin_index,
		"pal": {},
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
			s["pal"] = {
				"cloth": Color(0.92, 0.92, 0.92), "cloth2": Color(0.25, 0.25, 0.25),
				"trim": GOLD, "accent": Color(0.92, 0.30, 0.22),
				"cape": Color(0.30, 0.30, 0.30), "glowc": Color(0.70, 0.92, 1.0),
			}
		"rin":
			s["bulk"] = 0.88
			s["shoulder_x"] = 0.26
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.88
			s["pal"] = {
				"cloth": Color(0.95, 0.34, 0.30), "cloth2": Color(0.30, 0.30, 0.30),
				"trim": Color(0.96, 0.62, 0.24), "accent": Color(0.55, 0.85, 1.0),
				"hair": Color(0.97, 0.58, 0.24), "cape": Color(0.96, 0.55, 0.24),
				"glowc": Color(0.55, 0.85, 1.0),
			}
		"kenta":
			s["bulk"] = 0.98
			s["plate"] = 0.60
			s["dark"] = 0.20
			s["pal"] = {
				"cloth": Color(0.42, 0.42, 0.42), "cloth2": Color(0.30, 0.30, 0.30),
				"trim": Color(0.55, 0.42, 0.26), "accent": Color(1.0, 0.86, 0.35),
				"hair": Color(0.92, 0.93, 0.92), "cape": Color(0.26, 0.26, 0.26),
				"glowc": Color(1.0, 0.86, 0.25),
			}
		"grom":
			s["bulk"] = 1.22
			s["shoulder_x"] = 0.36
			s["hip_x"] = 0.18
			s["head_r"] = 0.135
			s["plate"] = 0.34
			s["dark"] = 0.18
			s["weapon_r_rot"] = Vector3(-0.20, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.34, 0.34, 0.34), "cloth2": Color(0.30, 0.30, 0.30),
				"trim": GOLD, "accent": Color(1.0, 0.78, 0.30),
				"hair": Color(0.95, 0.92, 0.80), "cape": Color(0.24, 0.24, 0.24),
				"glowc": Color(1.0, 0.78, 0.30),
			}
		"mira":
			s["bulk"] = 0.94
			s["shoulder_x"] = 0.28
			s["plate"] = 0.80
			s["pal"] = {
				"cloth": Color(0.52, 0.52, 0.52), "cloth2": Color(0.42, 0.42, 0.42),
				"trim": GOLD, "accent": Color(1.0, 0.92, 0.55),
				"cape": Color(0.92, 0.92, 0.92), "glowc": Color(1.0, 0.90, 0.58),
			}
		"ten":
			s["bulk"] = 0.88
			s["shoulder_x"] = 0.27
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.38
			s["dark"] = 0.16
			s["pal"] = {
				"cloth": Color(0.30, 0.30, 0.30), "cloth2": Color(0.10, 0.10, 0.10),
				"trim": Color(0.60, 0.34, 0.80), "accent": Color(0.70, 0.50, 1.0),
				"cape": Color(0.22, 0.22, 0.22), "glowc": Color(0.70, 0.50, 1.0),
			}
		"varg":
			s["bulk"] = 1.22
			s["shoulder_x"] = 0.35
			s["hip_x"] = 0.17
			s["head_r"] = 0.13
			s["plate"] = 0.34
			s["dark"] = 0.16
			s["weapon_r_rot"] = Vector3(-0.55, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.24, 0.24, 0.24), "cloth2": Color(0.18, 0.18, 0.18),
				"trim": STEEL, "accent": Color(1.0, 0.62, 0.30),
				"hair": Color(0.18, 0.18, 0.18), "cape": Color(0.24, 0.24, 0.24),
				"glowc": Color(1.0, 0.62, 0.30),
			}
		"tkach":
			s["bulk"] = 0.92
			s["shoulder_x"] = 0.28
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.90
			s["dark"] = 0.24
			s["weapon_r_rot"] = Vector3(-0.18, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.88, 0.22, 0.20), "cloth2": Color(0.20, 0.32, 0.72),
				"trim": Color(0.58, 0.58, 0.58), "accent": Color(0.55, 0.80, 1.0),
				"ink": Color(0.09, 0.11, 0.20), "cape": Color(0.30, 0.18, 0.20),
				"glowc": Color(0.55, 0.80, 1.0),
			}
		"bagram":
			s["bulk"] = 1.00
			s["shoulder_x"] = 0.31
			s["hip_x"] = 0.16
			s["head_r"] = 0.13
			s["plate"] = 0.62
			s["dark"] = 0.22
			s["weapon_r_rot"] = Vector3(-0.10, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.62, 0.14, 0.22), "cloth2": Color(0.38, 0.08, 0.14),
				"trim": Color(0.95, 0.78, 0.30), "accent": Color(0.95, 0.16, 0.18),
				"hair": Color(0.95, 0.78, 0.30), "cape": Color(0.62, 0.14, 0.22),
				"glowc": Color(1.0, 0.85, 0.22),
			}
		"zvezdny":
			s["bulk"] = 1.14
			s["shoulder_x"] = 0.34
			s["hip_x"] = 0.17
			s["head_r"] = 0.135
			s["plate"] = 0.42
			s["dark"] = 0.18
			s["weapon_r_rot"] = Vector3(-0.12, 0.0, 0.0)
			s["glow_alpha"] = true
			s["pal"] = {
				"cloth": Color(0.22, 0.24, 0.30), "cloth2": Color(0.30, 0.32, 0.38),
				"trim": GOLD, "accent": Color(0.58, 0.78, 1.0),
				"cape": Color(0.18, 0.20, 0.26),
				"wisp": Color(0.60, 0.40, 1.0, 0.42),
				"wisp_trim": Color(1.0, 0.80, 0.30, 0.52),
				"glowc": Color(0.58, 0.78, 1.0),
			}
		"assassin":
			s["bulk"] = 0.98
			s["shoulder_x"] = 0.29
			s["hip_x"] = 0.15
			s["head_r"] = 0.12
			s["plate"] = 0.88
			s["dark"] = 0.20
			s["weapon_r_rot"] = Vector3(-0.12, 0.0, 0.0)
			s["weapon_l_rot"] = Vector3(-0.12, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.92, 0.92, 0.88), "cloth2": Color(0.86, 0.86, 0.82),
				"trim": Color(0.35, 0.26, 0.18), "accent": Color(0.78, 0.18, 0.18),
				"cape": Color(0.90, 0.90, 0.86), "glowc": Color(0.80, 0.90, 1.0),
			}
		"lis":
			s["bulk"] = 0.90
			s["shoulder_x"] = 0.27
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.88
			s["dark"] = 0.20
			s["weapon_r_rot"] = Vector3(-0.10, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.95, 0.52, 0.16), "cloth2": Color(0.16, 0.16, 0.16),
				"trim": Color(0.38, 0.40, 0.46), "accent": Color(0.45, 0.85, 1.0),
				"hair": Color(0.98, 0.86, 0.46), "cape": Color(0.20, 0.18, 0.16),
				"glowc": Color(0.45, 0.85, 1.0),
			}
		"zhalo":
			s["bulk"] = 0.90
			s["shoulder_x"] = 0.28
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.55
			s["dark"] = 0.16
			s["weapon_r_rot"] = Vector3(-0.12, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.92, 0.74, 0.18), "cloth2": Color(0.10, 0.10, 0.10),
				"trim": Color(0.30, 0.28, 0.26), "accent": Color(1.0, 0.45, 0.12),
				"cape": Color(0.16, 0.14, 0.12), "glowc": Color(1.0, 0.62, 0.16),
			}
		"milost":
			s["bulk"] = 0.94
			s["shoulder_x"] = 0.28
			s["hip_x"] = 0.14
			s["head_r"] = 0.12
			s["plate"] = 0.80
			s["dark"] = 0.30
			s["weapon_r_rot"] = Vector3(-0.10, 0.0, 0.0)
			s["glow_alpha"] = true
			s["pal"] = {
				"cloth": Color(0.92, 0.90, 0.84), "cloth2": Color(0.82, 0.78, 0.68),
				"trim": GOLD, "accent": Color(1.0, 0.94, 0.70),
				"cape": Color(0.90, 0.90, 0.94), "glowc": Color(1.0, 0.90, 0.55),
			}
		"pepel":
			s["bulk"] = 1.24
			s["shoulder_x"] = 0.37
			s["hip_x"] = 0.18
			s["head_r"] = 0.135
			s["plate"] = 0.40
			s["dark"] = 0.18
			s["weapon_r_rot"] = Vector3(-0.16, 0.0, 0.0)
			s["weapon_l_rot"] = Vector3(-0.10, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.60, 0.56, 0.52), "cloth2": Color(0.42, 0.36, 0.32),
				"trim": Color(0.48, 0.44, 0.40), "accent": Color(0.72, 0.16, 0.14),
				"hair": Color(0.30, 0.26, 0.24), "cape": Color(0.40, 0.34, 0.30),
				"glowc": Color(1.0, 0.42, 0.16),
			}
		"klinok":
			s["bulk"] = 0.96
			s["shoulder_x"] = 0.29
			s["hip_x"] = 0.15
			s["head_r"] = 0.12
			s["plate"] = 0.70
			s["dark"] = 0.20
			s["weapon_r_rot"] = Vector3(-0.10, 0.0, 0.0)
			s["weapon_l_rot"] = Vector3(-0.10, 0.0, 0.0)
			s["pal"] = {
				"cloth": Color(0.42, 0.48, 0.36), "cloth2": Color(0.30, 0.34, 0.28),
				"trim": Color(0.82, 0.82, 0.78), "accent": Color(0.90, 0.92, 0.88),
				"hair": Color(0.18, 0.16, 0.15), "cape": Color(0.30, 0.36, 0.28),
				"glowc": Color(0.80, 0.90, 0.80),
			}
	var v := _hero_variant(hero_id, skin_index)
	if not v.is_empty():
		var vp: Dictionary = v.get("pal", {})
		if not vp.is_empty():
			var base_pal: Dictionary = s["pal"]
			var pal: Dictionary = base_pal.duplicate()
			for k in vp:
				pal[k] = vp[k]
			s["pal"] = pal
		for k in v:
			if k != "pal":
				s[k] = v[k]
	return s


## Скины 1/2: палитра + skin_kind + вариант оружия и 1–2 новых деталей.
## Ключ "pal" перекрывает базовую палитру героя, остальное — флаги для билдера.
static func _hero_variant(hero_id: String, skin: int) -> Dictionary:
	if skin <= 0:
		return {}
	match hero_id:
		"atlas":
			if skin == 1:
				return {"kind": "gold", "weapon": "greatsword", "detail": "crown", "pal": {
					"cloth": Color(0.88, 0.80, 0.60), "cloth2": Color(0.52, 0.42, 0.24),
					"trim": Color(1.0, 0.90, 0.55), "accent": Color(0.95, 0.72, 0.30),
					"cape": Color(0.80, 0.66, 0.38), "glowc": Color(1.0, 0.92, 0.62)}}
			return {"kind": "obsidian", "weapon": "maul", "detail": "spikes", "pal": {
				"cloth": Color(0.30, 0.32, 0.38), "cloth2": Color(0.14, 0.15, 0.19),
				"trim": Color(0.48, 0.34, 0.30), "accent": Color(0.80, 0.16, 0.14),
				"cape": Color(0.20, 0.20, 0.24), "glowc": Color(1.0, 0.38, 0.18)}}
		"kenta":
			if skin == 1:
				return {"kind": "ivory", "weapon": "katana", "detail": "wolf", "pal": {
					"cloth": Color(0.84, 0.82, 0.76), "cloth2": Color(0.54, 0.52, 0.48),
					"trim": Color(0.95, 0.86, 0.55), "hair": Color(0.96, 0.96, 0.94),
					"accent": Color(1.0, 0.90, 0.45), "cape": Color(0.82, 0.80, 0.74),
					"glowc": Color(1.0, 0.88, 0.40)}}
			return {"kind": "obsidian", "weapon": "short_pair", "detail": "hood", "pal": {
				"cloth": Color(0.26, 0.28, 0.36), "cloth2": Color(0.14, 0.15, 0.20),
				"trim": Color(0.45, 0.52, 0.62), "hair": Color(0.20, 0.21, 0.26),
				"accent": Color(0.55, 0.80, 1.0), "cape": Color(0.18, 0.20, 0.27),
				"glowc": Color(0.55, 0.85, 1.0)}}
		"rin":
			if skin == 1:
				return {"kind": "ivory", "weapon": "long_rifle", "detail": "hood_cape", "pal": {
					"cloth": Color(0.90, 0.91, 0.90), "cloth2": Color(0.55, 0.58, 0.62),
					"trim": Color(0.72, 0.74, 0.78), "hair": Color(0.92, 0.90, 0.86),
					"accent": Color(0.62, 0.88, 1.0), "cape": Color(0.84, 0.86, 0.86),
					"glowc": Color(0.62, 0.90, 1.0)}}
			return {"kind": "obsidian", "weapon": "pistols", "detail": "visor", "pal": {
				"cloth": Color(0.20, 0.22, 0.28), "cloth2": Color(0.10, 0.11, 0.14),
				"trim": Color(0.42, 0.44, 0.50), "hair": Color(0.16, 0.17, 0.21),
				"accent": Color(0.90, 0.26, 0.30), "cape": Color(0.14, 0.15, 0.19),
				"glowc": Color(0.95, 0.32, 0.32)}}
		"mira":
			if skin == 1:
				return {"kind": "ivory", "weapon": "lamp_staff", "detail": "veil", "pal": {
					"cloth": Color(0.92, 0.90, 0.84), "cloth2": Color(0.80, 0.78, 0.72),
					"trim": Color(1.0, 0.86, 0.48), "cape": Color(0.96, 0.95, 0.92),
					"accent": Color(1.0, 0.94, 0.68), "glowc": Color(1.0, 0.92, 0.60)}}
			return {"kind": "jade", "weapon": "scythe", "detail": "horn_hood", "pal": {
				"cloth": Color(0.28, 0.24, 0.34), "cloth2": Color(0.16, 0.14, 0.22),
				"trim": Color(0.55, 0.42, 0.62), "cape": Color(0.20, 0.18, 0.28),
				"accent": Color(0.85, 0.55, 1.0), "glowc": Color(0.80, 0.50, 1.0)}}
		"grom":
			if skin == 1:
				return {"kind": "gold", "weapon": "giant_axe", "detail": "crown", "pal": {
					"cloth": Color(0.92, 0.72, 0.34), "cloth2": Color(0.58, 0.40, 0.18),
					"trim": Color(1.0, 0.92, 0.60), "hair": Color(0.98, 0.94, 0.82),
					"accent": Color(1.0, 0.84, 0.40), "glowc": Color(1.0, 0.84, 0.40)}}
			return {"kind": "ember", "weapon": "forge_hammer", "detail": "ember", "pal": {
				"cloth": Color(0.22, 0.22, 0.24), "cloth2": Color(0.10, 0.10, 0.11),
				"trim": Color(0.55, 0.30, 0.16), "hair": Color(0.30, 0.28, 0.26),
				"accent": Color(1.0, 0.42, 0.14), "glowc": Color(1.0, 0.44, 0.14)}}
		"ten":
			if skin == 1:
				return {"kind": "ivory", "weapon": "daggers", "detail": "bone_mask", "pal": {
					"cloth": Color(0.86, 0.84, 0.78), "cloth2": Color(0.58, 0.56, 0.50),
					"trim": Color(0.92, 0.90, 0.82), "cape": Color(0.80, 0.78, 0.72),
					"accent": Color(0.80, 1.0, 0.86), "glowc": Color(0.80, 1.0, 0.86)}}
			return {"kind": "ember", "weapon": "claws", "detail": "wraps", "pal": {
				"cloth": Color(0.42, 0.12, 0.14), "cloth2": Color(0.20, 0.06, 0.08),
				"trim": Color(0.78, 0.24, 0.22), "cape": Color(0.30, 0.08, 0.10),
				"accent": Color(1.0, 0.30, 0.24), "glowc": Color(1.0, 0.32, 0.24)}}
		"varg":
			if skin == 1:
				return {"kind": "obsidian", "weapon": "greatsword", "detail": "helm", "pal": {
					"cloth": Color(0.18, 0.19, 0.24), "cloth2": Color(0.10, 0.10, 0.13),
					"trim": Color(0.62, 0.66, 0.74), "hair": Color(0.12, 0.12, 0.16),
					"cape": Color(0.14, 0.15, 0.19), "accent": Color(0.72, 0.86, 1.0),
					"glowc": Color(0.75, 0.88, 1.0)}}
			return {"kind": "ivory", "weapon": "cleaver", "detail": "bone", "pal": {
				"cloth": Color(0.78, 0.74, 0.62), "cloth2": Color(0.44, 0.40, 0.32),
				"trim": Color(0.90, 0.86, 0.74), "hair": Color(0.62, 0.58, 0.48),
				"cape": Color(0.66, 0.62, 0.52), "accent": Color(0.90, 0.55, 0.30),
				"glowc": Color(1.0, 0.60, 0.30)}}
		"tkach":
			if skin == 1:
				return {"kind": "gold", "weapon": "gold_whip", "detail": "hood_cape", "pal": {
					"cloth": Color(0.94, 0.90, 0.78), "cloth2": Color(1.0, 0.82, 0.40),
					"trim": GOLD, "accent": Color(1.0, 0.92, 0.60),
					"ink": Color(0.25, 0.20, 0.14), "cape": Color(0.86, 0.82, 0.70),
					"glowc": Color(1.0, 0.94, 0.66)}}
			return {"kind": "obsidian", "weapon": "web_pair", "detail": "hood", "pal": {
				"cloth": Color(0.10, 0.10, 0.12), "cloth2": Color(0.95, 0.78, 0.30),
				"trim": GOLD, "accent": Color(1.0, 0.85, 0.35),
				"ink": Color(0.02, 0.02, 0.03), "cape": Color(0.07, 0.07, 0.09),
				"glowc": Color(1.0, 0.86, 0.40)}}
		"bagram":
			if skin == 1:
				return {"kind": "gold", "weapon": "gold_claws", "detail": "crown_cape", "pal": {
					"cloth": Color(0.90, 0.76, 0.42), "cloth2": Color(0.55, 0.38, 0.16),
					"trim": Color(1.0, 0.92, 0.62), "hair": Color(0.98, 0.94, 0.80),
					"accent": Color(0.86, 0.12, 0.16), "cape": Color(0.78, 0.62, 0.34),
					"glowc": Color(1.0, 0.88, 0.42)}}
			return {"kind": "obsidian", "weapon": "scythe", "detail": "wings", "pal": {
				"cloth": Color(0.30, 0.08, 0.12), "cloth2": Color(0.14, 0.04, 0.07),
				"trim": Color(0.58, 0.20, 0.22), "hair": Color(0.42, 0.34, 0.30),
				"accent": Color(1.0, 0.16, 0.22), "cape": Color(0.22, 0.06, 0.09),
				"glowc": Color(1.0, 0.22, 0.26)}}
		"zvezdny":
			if skin == 1:
				return {"kind": "ivory", "weapon": "stand_blade", "detail": "crown_cape", "pal": {
					"cloth": Color(0.92, 0.90, 0.84), "cloth2": Color(0.78, 0.74, 0.66),
					"trim": GOLD, "accent": Color(1.0, 0.90, 0.55), "cape": Color(0.80, 0.78, 0.72),
					"wisp": Color(1.0, 0.86, 0.45, 0.45), "wisp_trim": Color(1.0, 0.94, 0.70, 0.55),
					"glowc": Color(1.0, 0.90, 0.55)}}
			return {"kind": "obsidian", "weapon": "stand_fists", "detail": "cape", "pal": {
				"cloth": Color(0.24, 0.20, 0.34), "cloth2": Color(0.14, 0.12, 0.20),
				"trim": Color(0.62, 0.52, 0.82), "accent": Color(0.80, 0.60, 1.0),
				"cape": Color(0.18, 0.14, 0.28),
				"wisp": Color(0.55, 0.35, 0.95, 0.50), "wisp_trim": Color(0.80, 0.60, 1.0, 0.55),
				"glowc": Color(0.82, 0.62, 1.0)}}
		"assassin":
			if skin == 1:
				return {"kind": "ivory", "weapon": "long_dagger", "detail": "gold_hood", "pal": {
					"cloth": Color(0.94, 0.92, 0.84), "cloth2": Color(0.80, 0.76, 0.66),
					"trim": Color(0.95, 0.84, 0.50), "accent": Color(0.86, 0.22, 0.18),
					"cape": Color(0.88, 0.86, 0.78), "glowc": Color(1.0, 0.90, 0.60)}}
			return {"kind": "obsidian", "weapon": "crossbow", "detail": "mask", "pal": {
				"cloth": Color(0.16, 0.16, 0.19), "cloth2": Color(0.10, 0.10, 0.12),
				"trim": Color(0.42, 0.20, 0.20), "accent": Color(0.78, 0.14, 0.16),
				"cape": Color(0.12, 0.12, 0.14), "glowc": Color(0.95, 0.30, 0.30)}}
		"lis":
			if skin == 1:
				return {"kind": "frost", "weapon": "twin_kunai", "detail": "anbu", "pal": {
					"cloth": Color(0.86, 0.88, 0.92), "cloth2": Color(0.20, 0.30, 0.52),
					"trim": Color(0.55, 0.62, 0.70), "hair": Color(0.90, 0.92, 0.95),
					"accent": Color(0.55, 0.85, 1.0), "cape": Color(0.76, 0.80, 0.86),
					"glowc": Color(0.60, 0.90, 1.0)}}
			return {"kind": "obsidian", "weapon": "moon_pair", "detail": "moon_hood", "pal": {
				"cloth": Color(0.42, 0.38, 0.66), "cloth2": Color(0.16, 0.14, 0.26),
				"trim": Color(0.58, 0.52, 0.76), "hair": Color(0.80, 0.82, 0.92),
				"accent": Color(0.75, 0.65, 1.0), "cape": Color(0.26, 0.22, 0.40),
				"glowc": Color(0.80, 0.70, 1.0)}}
		"zhalo":
			if skin == 1:
				return {"kind": "gold", "weapon": "long_harpoon", "detail": "horns", "pal": {
					"cloth": Color(0.98, 0.84, 0.30), "cloth2": Color(0.42, 0.20, 0.10),
					"trim": Color(1.0, 0.72, 0.28), "accent": Color(1.0, 0.55, 0.12),
					"cape": Color(0.35, 0.18, 0.08), "glowc": Color(1.0, 0.78, 0.30)}}
			return {"kind": "ember", "weapon": "chain_hook", "detail": "ash_cape", "pal": {
				"cloth": Color(0.24, 0.22, 0.20), "cloth2": Color(0.10, 0.09, 0.09),
				"trim": Color(0.48, 0.34, 0.26), "accent": Color(1.0, 0.30, 0.10),
				"cape": Color(0.14, 0.12, 0.11), "glowc": Color(1.0, 0.34, 0.10)}}
		"milost":
			if skin == 1:
				return {"kind": "gold", "weapon": "censer", "detail": "halo_big", "pal": {
					"cloth": Color(0.96, 0.84, 0.52), "cloth2": Color(0.72, 0.56, 0.28),
					"trim": Color(1.0, 0.94, 0.68), "accent": Color(1.0, 0.86, 0.40),
					"cape": Color(0.90, 0.78, 0.46), "glowc": Color(1.0, 0.82, 0.30)}}
			return {"kind": "obsidian", "weapon": "light_spear", "detail": "halo_broken", "pal": {
				"cloth": Color(0.30, 0.30, 0.38), "cloth2": Color(0.16, 0.16, 0.22),
				"trim": Color(0.62, 0.54, 0.44), "accent": Color(0.90, 0.40, 0.30),
				"cape": Color(0.20, 0.20, 0.26), "glowc": Color(1.0, 0.42, 0.26)}}
		"pepel":
			if skin == 1:
				return {"kind": "gold", "weapon": "spear_shield", "detail": "crest", "pal": {
					"cloth": Color(0.86, 0.74, 0.48), "cloth2": Color(0.60, 0.42, 0.22),
					"trim": Color(0.96, 0.86, 0.58), "accent": Color(0.80, 0.20, 0.16),
					"hair": Color(0.36, 0.30, 0.26),
					"cape": Color(0.70, 0.30, 0.22), "glowc": Color(1.0, 0.82, 0.40)}}
			return {"kind": "ember", "weapon": "twin_blade", "detail": "burn", "pal": {
				"cloth": Color(0.52, 0.20, 0.18), "cloth2": Color(0.28, 0.10, 0.09),
				"trim": Color(0.66, 0.34, 0.22), "accent": Color(1.0, 0.24, 0.14),
				"hair": Color(0.20, 0.12, 0.10),
				"cape": Color(0.34, 0.12, 0.10), "glowc": Color(1.0, 0.34, 0.12)}}
		"klinok":
			if skin == 1:
				return {"kind": "ivory", "weapon": "odm_pair", "detail": "cloak", "pal": {
					"cloth": Color(0.72, 0.76, 0.62), "cloth2": Color(0.46, 0.50, 0.40),
					"trim": Color(0.90, 0.90, 0.86), "accent": Color(0.92, 0.94, 0.90),
					"hair": Color(0.20, 0.18, 0.16), "cape": Color(0.30, 0.42, 0.28),
					"glowc": Color(0.85, 0.95, 0.80)}}
			return {"kind": "obsidian", "weapon": "long_blade", "detail": "hood", "pal": {
				"cloth": Color(0.16, 0.17, 0.20), "cloth2": Color(0.10, 0.10, 0.12),
				"trim": Color(0.40, 0.42, 0.46), "accent": Color(0.60, 0.62, 0.66),
				"hair": Color(0.10, 0.09, 0.09), "cape": Color(0.11, 0.12, 0.14),
				"glowc": Color(0.70, 0.80, 0.90)}}
	return {}


static func _hero_meshes(hero_id: String, skin_index := 0) -> Dictionary:
	var key := "%s:%d" % [hero_id, skin_index]
	if _hero_cache.has(key):
		return _hero_cache[key]
	# Совместимость со старым ключом (только базовый скин).
	if skin_index == 0 and _hero_cache.has(hero_id):
		return _hero_cache[hero_id]
	var s := _hero_spec(hero_id, skin_index)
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
		"kenta":
			_build_kenta(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"rin":
			_build_rin(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"mira":
			_build_mira(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"grom":
			_build_grom(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"ten":
			_build_ten(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"varg":
			_build_varg(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"tkach":
			_build_tkach(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"bagram":
			_build_bagram(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"zvezdny":
			_build_zvezdny(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"assassin":
			_build_assassin(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"lis":
			_build_lis(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"zhalo":
			_build_zhalo(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"milost":
			_build_milost(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"pepel":
			_build_pepel(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		"klinok":
			_build_klinok(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)
		_:
			_build_atlas(body, arm_up_l, arm_up_r, arm_low_l, arm_low_r, leg_up, leg_low, cloak, wr, wl, wr_glow, glow, s)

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
		"skin_kind": String(s.get("kind", "paint")),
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
	_hero_cache[key] = out
	if skin_index == 0:
		_hero_cache[hero_id] = out
	return out


## Общий гуманоид: голова ≈1/7 роста, плечи шире бёдер, локти/колени посередине,
## тёмные суставы-сферы, стопы на земле (Y=0). Корпус собран из фасочных плит:
## плоская коробка на груди/тазе читается как ящик, фаска даёт скат на кромке.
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

	# --- таз, пояс с пряжкой, живот.
	_b_bevel(body, Vector3(0.40, 0.22, 0.28) * bulk, Vector3(0.0, 0.97, 0.0), _shade(0.48), 0.045)
	_b_bevel(body, Vector3(0.43, 0.10, 0.31) * bulk, Vector3(0.0, 1.065, 0.0), _shade(dark), 0.020)
	_b_bevel(body, Vector3(0.09, 0.075, 0.045) * bulk, Vector3(0.0, 1.065, 0.155 * bulk), _shade(minf(1.0, dark + 0.42)), 0.012)
	_b_bevel(body, Vector3(0.35, 0.20, 0.26) * bulk, Vector3(0.0, 1.17, 0.0), _shade(0.60), 0.040)
	# Набедренники: боковые и передние пластины поверх бедра.
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.15, 0.22, 0.23) * bulk, Vector3(0.16 * bulk * side, 0.86, 0.015), _shade(0.38), 0.030, Vector3(0.0, 0.0, -0.12 * side))
		_b_bevel(body, Vector3(0.12, 0.20, 0.05) * bulk, Vector3(0.10 * bulk * side, 0.845, 0.135 * bulk), _shade(0.44), 0.016, Vector3(0.0, 0.0, 0.08 * side))

	# --- грудная клетка, нагрудная плита, рёбра пресса, спинная пластина, ворот.
	_b_bevel(body, Vector3(0.48, 0.28, 0.30) * bulk, Vector3(0.0, 1.33, 0.0), _shade(plate), 0.050)
	_b_bevel(body, Vector3(0.52, 0.13, 0.31) * bulk, Vector3(0.0, 1.455, 0.0), _shade(minf(1.0, plate + 0.12)), 0.035)
	_b_bevel(body, Vector3(0.34, 0.27, 0.06) * bulk, Vector3(0.0, 1.33, 0.155 * bulk), _shade(minf(1.0, plate + 0.08)), 0.024)
	_b_bevel(body, Vector3(0.30, 0.05, 0.05) * bulk, Vector3(0.0, 1.185, 0.148 * bulk), _shade(plate * 0.9), 0.014)
	for i in 2:
		_b_bevel(body, Vector3(0.18, 0.022, 0.035) * bulk, Vector3(0.0, 1.225 + 0.055 * float(i), 0.152 * bulk), _shade(plate * 0.82), 0.008)
	_b_bevel(body, Vector3(0.38, 0.34, 0.06) * bulk, Vector3(0.0, 1.33, -0.16 * bulk), _shade(plate * 0.6), 0.028)
	_b_bevel(body, Vector3(0.30, 0.075, 0.25) * bulk, Vector3(0.0, 1.535, -0.005), _shade(maxf(plate, 0.55)), 0.024)

	# --- плечевые и тазобедренные суставы: тёмные сферы между плитами.
	for side in [-1.0, 1.0]:
		_b_sphere(body, 0.088 * bulk, Vector3(sw * side, SHOULDER_Y, 0.0), JOINT, 7)
		_b_bevel(body, Vector3(0.15, 0.09, 0.19) * bulk, Vector3((sw - 0.055) * side, SHOULDER_Y + 0.045, 0.0), _shade(0.62), 0.024)
		_b_sphere(body, 0.078 * bulk, Vector3(hw * side, HIP_Y, 0.0), JOINT, 6)

	# --- шея и голова: череп, челюсть, скулы, надбровная дуга, тёмное лицо.
	_b_cyl(body, 0.062 * bulk, 0.085 * bulk, 0.14, Vector3(0.0, 1.57, 0.0), JOINT, Vector3.ZERO, 8)
	_add_mesh(body, _sphere(hr, 10), _tf(Vector3(0.0, hy, 0.0), Vector3.ZERO, Vector3(0.96, 1.04, 0.98)), _shade(0.92))
	_b_bevel(body, Vector3(hr * 1.28, hr * 0.56, hr * 0.92), Vector3(0.0, hy - hr * 0.44, hr * 0.14), _shade(0.78), 0.026)
	_b_bevel(body, Vector3(hr * 0.52, hr * 0.17, hr * 0.30), Vector3(0.0, hy - hr * 0.70, hr * 0.52), _shade(0.70), 0.012)
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(hr * 0.26, hr * 0.16, hr * 0.34), Vector3(hr * 0.53 * side, hy - hr * 0.12, hr * 0.55), _shade(0.84), 0.010)
	_b_bevel(body, Vector3(hr * 1.18, hr * 0.15, hr * 0.22), Vector3(0.0, hy + hr * 0.33, hr * 0.80), _shade(0.58), 0.012)
	_b_bevel(body, Vector3(hr * 1.02, hr * 0.40, 0.03), Vector3(0.0, hy - hr * 0.03, hr * 0.96), _shade(0.10), 0.008)

	_arm_upper(arm_up_l, s)
	_arm_upper(arm_up_r, s)
	_arm_lower(arm_low_l, s)
	_arm_lower(arm_low_r, s)
	_leg_upper(leg_up, s)
	_leg_lower(leg_low, s)
	_foot_base(foot, s)


## Верх руки: пивот в плече, сустав локтя на середине. Одинаково для L/R.
## Наплечник — два слоя с фаской, бицепс — сужёная призма.
static func _arm_upper(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_bevel(batch, Vector3(0.20, 0.12, 0.25) * bulk, Vector3(0.0, -0.015, 0.0), _shade(0.66), 0.035)
	_b_bevel(batch, Vector3(0.22, 0.045, 0.27) * bulk, Vector3(0.0, 0.048, 0.0), _shade(0.88), 0.016)
	_b_bevel(batch, Vector3(0.17, 0.07, 0.23) * bulk, Vector3(0.0, -0.102, 0.008), _shade(0.56), 0.020, Vector3(0.0, 0.0, 0.055))
	_b_sphere(batch, 0.060 * bulk, Vector3(0.0, -0.03, 0.0), JOINT, 6)
	_b_prism(batch, Vector2(0.145, 0.155) * bulk, Vector2(0.115, 0.125) * bulk, 0.27, Vector3(0.0, -0.145, 0.0), _shade(0.72), 0.32)
	_b_bevel(batch, Vector3(0.09, 0.14, 0.11) * bulk, Vector3(0.0, -0.17, 0.045), _shade(0.82), 0.018)
	# Сустав локтя остаётся на плечевой части, чтобы не рвать силуэт при сгибе.
	_b_sphere(batch, 0.060 * bulk, Vector3(0.0, -ELBOW_DROP, 0.005), JOINT, 6)


## Низ руки (меш ребёнка Elbow): координаты от локтя. Предплечье сужается,
## на запястье — объёмная рукавица с блоком пальцев и большим пальцем.
static func _arm_lower(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_prism(batch, Vector2(0.12, 0.13) * bulk, Vector2(0.095, 0.105) * bulk, 0.24, Vector3(0.0, -0.13, 0.005), _shade(0.76), 0.30)
	_b_bevel(batch, Vector3(0.13, 0.16, 0.14) * bulk, Vector3(0.0, -0.15, 0.012), _shade(0.90), 0.024)
	_b_bevel(batch, Vector3(0.135, 0.035, 0.145) * bulk, Vector3(0.0, -0.235, 0.012), _shade(0.98), 0.012)
	_b_sphere(batch, 0.044 * bulk, Vector3(0.0, -0.265, 0.02), JOINT, 6)
	_b_bevel(batch, Vector3(0.085, 0.105, 0.10) * bulk, Vector3(0.0, -0.315, 0.025), _shade(0.55), 0.020)
	_b_bevel(batch, Vector3(0.080, 0.055, 0.065) * bulk, Vector3(0.0, -0.358, 0.058), _shade(0.66), 0.014)
	_b_bevel(batch, Vector3(0.032, 0.065, 0.038) * bulk, Vector3(0.030 * bulk, -0.315, 0.072), _shade(0.50), 0.010, Vector3(0.35, 0.0, -0.25))


## Верх ноги: пивот в бедре, сустав колена на середине.
static func _leg_upper(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_sphere(batch, 0.078 * bulk, Vector3.ZERO, JOINT, 6)
	_b_prism(batch, Vector2(0.185, 0.195) * bulk, Vector2(0.15, 0.16) * bulk, 0.37, Vector3(0.0, -0.205, 0.0), _shade(0.72), 0.30)
	_b_bevel(batch, Vector3(0.14, 0.22, 0.06) * bulk, Vector3(0.0, -0.21, 0.075 * bulk), _shade(0.88), 0.020)
	# Коленный сустав не вращается вместе с голенью.
	_b_sphere(batch, 0.066 * bulk, Vector3(0.0, -KNEE_DROP, 0.01), JOINT, 6)
	_b_bevel(batch, Vector3(0.13, 0.11, 0.07) * bulk, Vector3(0.0, -KNEE_DROP, 0.078 * bulk), _shade(0.98), 0.022)


## Низ ноги (меш ребёнка Knee): координаты от колена.
static func _leg_lower(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_prism(batch, Vector2(0.15, 0.16) * bulk, Vector2(0.11, 0.12) * bulk, 0.36, Vector3(0.0, -0.19, -0.005), _shade(0.66), 0.30)
	_b_bevel(batch, Vector3(0.115, 0.22, 0.06) * bulk, Vector3(0.0, -0.18, 0.072 * bulk), _shade(0.82), 0.018)
	_b_bevel(batch, Vector3(0.13, 0.055, 0.135) * bulk, Vector3(0.0, -0.30, 0.0), _shade(0.58), 0.016)
	_b_sphere(batch, 0.048 * bulk, Vector3(0.0, -(ANKLE_DROP - KNEE_DROP), 0.0), JOINT, 6)


## Стопа: пивот в лодыжке, подошва на земле (низ ≈ Y 0). Подошва, верх
## ботинка, носок и каблук — отдельные объёмы, чтобы стопа читалась сбоку.
static func _foot_base(batch: Array, s: Dictionary) -> void:
	var bulk := float(s["bulk"])
	_b_bevel(batch, Vector3(0.145, 0.032, 0.27) * bulk, Vector3(0.0, -0.078, 0.065), _shade(0.32), 0.012)
	_b_bevel(batch, Vector3(0.135, 0.075, 0.20) * bulk, Vector3(0.0, -0.048, 0.05), _shade(0.50), 0.022)
	_b_bevel(batch, Vector3(0.115, 0.065, 0.11) * bulk, Vector3(0.0, -0.058, 0.185), _shade(0.62), 0.020)
	_b_box(batch, Vector3(0.115, 0.05, 0.07) * bulk, Vector3(0.0, -0.052, -0.055), _shade(0.40))
	_b_bevel(batch, Vector3(0.12, 0.06, 0.12) * bulk, Vector3(0.0, 0.002, 0.0), _shade(0.45), 0.015)


static func _eyes(glow: Array, s: Dictionary, color: Color, one_eye := false) -> void:
	var hr := float(s["head_r"])
	var hy := float(s["head_y"])
	var bulk := float(s["bulk"])
	for side in [-1.0, 1.0]:
		if one_eye and side > 0.0:
			continue
		_b_sphere(glow, 0.020 * bulk, Vector3(0.048 * bulk * side, hy + 0.008, hr * 1.10), color, 6)


## Объёмный плащ: спинная панель с фаской и подкладкой, неровный подол из
## отдельных полос, перевязь на плечах и застёжки. Всё в cloak-батче, поэтому
## качается вместе с CloakPivot. panels — число полос подола (2–5).
static func _cloak_volume(
	batch: Array, width: float, drop: float, color: Color, trim: Color,
	panels := 3, thickness := 0.06, spread := 0.0, asym := 0.0,
	inner := Color(0.0, 0.0, 0.0, 0.0)
) -> void:
	var w := width
	var d := drop
	# CloakPivot стоит на z −0.14 внутри спины; панели уводим ещё назад,
	# иначе спинная пластина перекрывает плащ и виден только подол.
	var z0 := -0.095
	# Спинка кроится чуть уже снизу; фаска даёт толщину на кромке.
	_b_bevel(batch, Vector3(w, d * 0.86, thickness), Vector3(0.0, -d * 0.43 + 0.02, z0), color, 0.032, Vector3(0.0, 0.0, asym))
	if inner.a > 0.0:
		_b_bevel(batch, Vector3(w * 0.82, d * 0.76, thickness * 0.55), Vector3(0.0, -d * 0.44 + 0.03, z0 - thickness * 0.62), inner, 0.024, Vector3(0.0, 0.0, asym))
	# Подол: полосы разной длины и наклона — рваная кромка вместо ровной коробки.
	var bottom := -d * 0.86 + 0.02
	var n := maxi(panels, 2)
	for i in n:
		var t := float(i) / float(n - 1) - 0.5
		var pw := w / float(n) * 1.05
		var plen := d * (0.10 + 0.055 * float((i * 3) % 3))
		var tilt := t * spread + 0.025 * float(i % 2)
		_b_bevel(batch, Vector3(pw, plen, thickness * 0.85),
			Vector3(t * (w - pw) + asym * d * 0.4, bottom - plen * 0.45, z0 - 0.012 - 0.004 * float(i % 2)),
			color.darkened(0.025 * float(i % 3)), 0.018, Vector3(0.0, 0.0, tilt))
	# Крепление: перевязь через плечи и две застёжки.
	_b_bevel(batch, Vector3(w * 1.04, 0.09, thickness * 1.55), Vector3(0.0, 0.035, z0 + 0.042), trim, 0.018, Vector3(0.0, 0.0, asym))
	for side in [-1.0, 1.0]:
		_b_box(batch, Vector3(0.075, 0.075, thickness * 1.7), Vector3(w * 0.40 * side, 0.048, z0 + 0.052), trim, Vector3(0.0, 0.0, 0.20 * side))
		_b_sphere(batch, 0.026, Vector3(w * 0.40 * side, 0.055, z0 + 0.075), trim.lightened(0.18), 5)


static func _build_atlas(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var skin := int(s.get("skin", 0))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var accent := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	var glowc := _pc(pal, "glowc")
	# Грудь: решётка, плиты, золотые кромки, выхлопы за плечами.
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.20, 0.15, 0.05), Vector3(0.16 * side, 1.37, 0.17), accent, 0.014)
		_b_bevel(body, Vector3(0.19, 0.04, 0.055), Vector3(0.16 * side, 1.45, 0.172), trim, 0.010)
		_b_box(body, Vector3(0.04, 0.10, 0.05), Vector3(0.24 * side, 1.24, 0.17), cloth2)
		_b_cyl(body, 0.032, 0.040, 0.20, Vector3(0.25 * side, 1.60, -0.17), cloth2, Vector3(0.0, 0.0, 0.22 * side), 6)
	for i in 4:
		_b_box(body, Vector3(0.032, 0.13, 0.045), Vector3(-0.09 + 0.06 * float(i), 1.41, 0.178), trim)
	_b_bevel(body, Vector3(0.22, 0.13, 0.03), Vector3(0.0, 1.34, 0.182), cloth2, 0.010)
	# Шлем с гребнями, нащёчниками и «ушами».
	_b_bevel(body, Vector3(0.22, 0.16, 0.23), Vector3(0.0, 1.80, -0.01), cloth, 0.038)
	_b_bevel(body, Vector3(0.24, 0.045, 0.24), Vector3(0.0, 1.725, -0.01), trim, 0.014)
	for i in 3:
		_b_box(body, Vector3(0.028, 0.16 - 0.03 * float(i), 0.16), Vector3(-0.055 + 0.055 * float(i), 1.88, -0.04), trim, Vector3(0.0, 0.0, 0.12 - 0.12 * float(i)))
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.055, 0.12, 0.14), Vector3(0.115 * side, 1.71, 0.04), cloth2, 0.014)
	# Визор-полоска и две яркие точки.
	_b_box(glow, Vector3(0.15, 0.03, 0.02), Vector3(0.0, 1.735, 0.139), glowc)
	for side in [-1.0, 1.0]:
		_b_sphere(glow, 0.016, Vector3(0.055 * side, 1.735, 0.145), glowc.lightened(0.25), 6)
	# Тяжёлые наплечники (верх руки).
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.23, 0.13, 0.28), Vector3(0.0, -0.01, 0.0), cloth, 0.034)
		_b_bevel(br, Vector3(0.25, 0.05, 0.30), Vector3(0.0, 0.055, 0.0), trim, 0.014)
	# Тяжёлые предплечья (низ руки, от локтя).
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.15, 0.17, 0.16), Vector3(0.0, -0.15, 0.012), cloth, 0.026)
		_b_bevel(br, Vector3(0.16, 0.045, 0.17), Vector3(0.0, -0.24, 0.012), trim, 0.012)
	if skin == 1:
		# Парадный венец: три высоких золотых шпиля.
		for i in 3:
			_b_cone(body, 0.022, 0.20 + 0.05 * float(i % 2), Vector3(-0.06 + 0.06 * float(i), 2.00, -0.01), trim, Vector3.ZERO, 5)
		_cloak_volume(cloak, 0.58, 0.92, cape, trim, 3, 0.07)
	elif skin == 2:
		# Обсидиановый штурм: шипы на наплечниках, щита нет.
		for br in [arm_up_l, arm_up_r]:
			_b_cone(br, 0.05, 0.20, Vector3(0.0, 0.14, -0.02), trim, Vector3(0.0, 0.0, 0.25), 5)
			_b_cone(br, 0.04, 0.15, Vector3(0.07, 0.10, 0.04), trim, Vector3(0.0, 0.0, -0.45), 5)
	if skin != 2:
		# Щит в левой руке — двигается вместе с ElbowL.
		_b_bevel(arm_low_l, Vector3(0.38, 0.52, 0.07), Vector3(-0.14, -0.16, 0.05), cloth, 0.028, Vector3(0.0, 0.16, 0.05))
		_b_bevel(arm_low_l, Vector3(0.42, 0.56, 0.03), Vector3(-0.14, -0.16, 0.015), cloth2, 0.014, Vector3(0.0, 0.16, 0.05))
		_b_sphere(arm_low_l, 0.080, Vector3(-0.14, -0.16, 0.10), trim, 8)
	match String(s.get("weapon", "hammer")):
		"greatsword":
			_weapon_greatsword(wr, cloth2.lightened(0.25), trim, 1.32)
		"maul":
			_weapon_maul(wr, cloth2.lightened(0.10), accent)
		_:
			# Молот «Стража».
			_b_cyl(wr, 0.045, 0.055, 0.92, Vector3(0.0, -0.12, 0.0), Color(0.30, 0.22, 0.16), Vector3.ZERO, 6)
			_b_box(wr, Vector3(0.36, 0.26, 0.24), Vector3(0.0, -0.68, 0.0), Color(0.62, 0.68, 0.75))
			_b_box(wr, Vector3(0.38, 0.07, 0.26), Vector3(0.0, -0.68, 0.0), trim)
			_b_box(wr, Vector3(0.10, 0.12, 0.10), Vector3(0.0, -0.87, 0.0), Color(0.36, 0.32, 0.28))


static func _build_kenta(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var skin := int(s.get("skin", 0))
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var hair := _pc(pal, "hair")
	var accent := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	# Кольчуга/кожа: слои, диагональные ремни, медальон.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.055, 0.30, 0.05), Vector3(0.12 * side, 1.33, 0.16), cloth2, Vector3(0.0, 0.0, 0.55 * side))
		_b_box(body, Vector3(0.18, 0.06, 0.31), Vector3(0.0, 1.50, 0.0), cloth)
	_b_box(body, Vector3(0.30, 0.05, 0.27), Vector3(0.0, 1.08, 0.0), trim)
	_b_sphere(glow, 0.024, Vector3(0.0, 1.40, 0.19), accent, 6)
	if detail == "hood":
		# Стальной капюшон и маска вместо волос.
		_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.86, -0.09), cloth2, Vector3(0.18, 0.0, 0.0), 8)
		_b_bevel(body, Vector3(0.25, 0.055, 0.23), Vector3(0.0, 1.65, 0.02), cloth2.darkened(0.05), 0.018)
		_b_bevel(body, Vector3(0.22, 0.15, 0.05), Vector3(0.0, 1.69, 0.10), Color(0.06, 0.07, 0.09), 0.014)
		_b_box(glow, Vector3(0.20, 0.03, 0.02), Vector3(0.0, 1.72, 0.135), accent)
	else:
		# Волосы: шапка, пряди, хвост.
		_b_bevel(body, Vector3(0.24, 0.16, 0.24), Vector3(0.0, 1.82, -0.02), hair, 0.038)
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.05, 0.26, Vector3(0.08 * side, 1.86, -0.08), hair.darkened(0.04), Vector3(-0.35, 0.0, 0.18 * side), 6)
		_b_cone(body, 0.07, 0.44, Vector3(0.0, 1.62, -0.20), hair.darkened(0.08), Vector3(2.55, 0.0, 0.0), 7)
	_eyes(glow, s, accent)
	# Ножны крест-накрест за спиной.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.55, 0.05), Vector3(0.14 * side, 1.50, -0.21), cloth2, Vector3(0.15, 0.0, 0.5 * side))
		_b_box(body, Vector3(0.035, 0.20, 0.035), Vector3(0.31 * side, 1.80, -0.24), trim, Vector3(0.15, 0.0, 0.5 * side))
		_b_box(body, Vector3(0.10, 0.035, 0.035), Vector3(0.27 * side, 1.71, -0.235), trim, Vector3(0.15, 0.0, 0.5 * side))
	if detail == "wolf":
		# Волчьи наплечники Школы Волка: череп-накладка и уши.
		for br in [arm_up_l, arm_up_r]:
			_b_bevel(br, Vector3(0.21, 0.07, 0.24), Vector3(0.0, 0.07, 0.0), trim, 0.016)
			_b_cone(br, 0.045, 0.16, Vector3(-0.05, 0.17, 0.0), trim, Vector3(0.0, 0.0, -0.35), 5)
			_b_cone(br, 0.045, 0.16, Vector3(0.05, 0.17, 0.0), trim, Vector3(0.0, 0.0, 0.35), 5)
	# Короткий плащ с неровным подолом.
	_cloak_volume(cloak, 0.56, 0.66, cape, trim, 3, 0.065, 0.10)
	match String(s.get("weapon", "twin")):
		"katana":
			_weapon_katana(wr, trim, 0.86)
		"short_pair":
			_weapon_short_blade(wr, trim)
			_weapon_short_blade(wl, trim)
		_:
			_weapon_blade(wr, 0.45, 0.50)
			_weapon_blade(wl, 0.45, 0.50)


static func _build_rin(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var skin := int(s.get("skin", 0))
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var hair := _pc(pal, "hair")
	var accent := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	# Костюм: панели, тонкая талия, высокий воротник.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.10, 0.16, 0.04), Vector3(0.10 * side, 1.34, 0.15), cloth)
		_b_box(body, Vector3(0.03, 0.22, 0.035), Vector3(0.16 * side, 1.20, 0.13), cloth2)
	_b_box(body, Vector3(0.26, 0.14, 0.10), Vector3(0.0, 1.58, -0.03), cloth, Vector3(-0.10, 0.0, 0.0))
	_b_box(body, Vector3(0.30, 0.05, 0.27), Vector3(0.0, 1.05, 0.0), trim)
	if detail == "hood_cape":
		# Белый снайперский капюшон с валиком у лица.
		_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.86, -0.09), cloth, Vector3(0.18, 0.0, 0.0), 8)
		_b_bevel(body, Vector3(0.26, 0.06, 0.24), Vector3(0.0, 1.645, 0.035), cloth.darkened(0.05), 0.018)
		_b_box(body, Vector3(0.21, 0.14, 0.05), Vector3(0.0, 1.70, 0.10), Color(0.10, 0.11, 0.13))
	elif detail == "visor":
		# Шлем-капюшон и тактический визор.
		_b_bevel(body, Vector3(0.25, 0.16, 0.25), Vector3(0.0, 1.80, -0.02), cloth, 0.035)
		_b_bevel(body, Vector3(0.26, 0.05, 0.26), Vector3(0.0, 1.72, 0.0), cloth2, 0.018)
		_b_box(glow, Vector3(0.19, 0.045, 0.03), Vector3(0.0, 1.735, 0.14), accent)
	else:
		# Волосы: шапка, чёлка, длинные пряди (в плаще — качаются).
		_b_bevel(body, Vector3(0.25, 0.16, 0.25), Vector3(0.0, 1.80, -0.02), hair, 0.038)
		_b_box(body, Vector3(0.08, 0.08, 0.04), Vector3(0.0, 1.79, 0.135), hair.lightened(0.08))
		_b_box(body, Vector3(0.20, 0.30, 0.08), Vector3(0.0, 1.58, -0.13), hair.darkened(0.06))
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.06, 0.22, Vector3(0.13 * side, 1.80, 0.04), hair, Vector3(0.15, 0.0, -0.5 * side), 6)
	_eyes(glow, s, accent)
	if detail == "hood_cape":
		# Снайперская накидка.
		_cloak_volume(cloak, 0.58, 0.94, cape, trim, 3, 0.07)
	else:
		# Пряди/полы плаща — объёмные клинья вместо плоских лент.
		_b_bevel(cloak, Vector3(0.16, 0.52, 0.09), Vector3(-0.07, -0.30, -0.01), cape, 0.025, Vector3(0.0, 0.0, 0.05))
		_b_bevel(cloak, Vector3(0.14, 0.44, 0.08), Vector3(0.08, -0.26, -0.02), cape.darkened(0.10), 0.022, Vector3(0.0, 0.0, -0.04))
		_cloak_volume(cloak, 0.40, 0.34, cape.darkened(0.05), trim, 2, 0.05)
	if detail == "visor":
		# Подсумки на бедре.
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.07, 0.12, 0.10), Vector3(0.20 * side, 0.92, 0.06), cloth2)
	match String(s.get("weapon", "rifle")):
		"long_rifle":
			_weapon_long_rifle(wr, trim, accent)
		"pistols":
			_weapon_pistol(wr, trim, accent)
			_weapon_pistol(wl, trim, accent)
		_:
			# Карабин справа, пистолет слева.
			_b_bevel(wr, Vector3(0.055, 0.080, 0.50), Vector3(0.0, -0.01, 0.12), cloth2, 0.014)
			_b_bevel(wr, Vector3(0.050, 0.13, 0.15), Vector3(0.0, -0.09, -0.14), cloth2.darkened(0.15), 0.012)
			_b_cyl(wr, 0.015, 0.015, 0.34, Vector3(0.0, 0.01, 0.50), cloth2.darkened(0.35), Vector3(PI * 0.5, 0.0, 0.0), 6)
			_b_cyl(wr, 0.026, 0.026, 0.13, Vector3(0.0, 0.065, 0.09), cloth2.darkened(0.22), Vector3(PI * 0.5, 0.0, 0.0), 6)
			_b_bevel(wr, Vector3(0.030, 0.030, 0.20), Vector3(0.0, 0.065, 0.05), accent, 0.008)
			_weapon_pistol(wl, trim, accent)


static func _build_mira(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var skin := int(s.get("skin", 0))
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var cape := _pc(pal, "cape")
	var accent := _pc(pal, "accent")
	var glowc := _pc(pal, "glowc")
	# Слоистые одежды: юбка, пояс, наплечные накидки.
	_b_cyl(body, 0.20, 0.29, 0.34, Vector3(0.0, 0.86, 0.0), cloth, Vector3.ZERO, 8)
	_b_cyl(body, 0.15, 0.21, 0.18, Vector3(0.0, 1.06, 0.0), cloth2, Vector3.ZERO, 8)
	_b_box(body, Vector3(0.34, 0.06, 0.30), Vector3(0.0, 1.08, 0.0), trim)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.10, 0.20, 0.30), Vector3(0.20 * side, 1.24, 0.0), cloth, Vector3(0.0, 0.0, 0.15 * side))
	# Капюшон и тень лица.
	if detail == "horn_hood":
		_b_cone(body, 0.20, 0.36, Vector3(0.0, 1.85, -0.09), cloth2, Vector3(0.18, 0.0, 0.0), 8)
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.040, 0.26, Vector3(0.16 * side, 1.95, -0.04), trim, Vector3(0.0, 0.0, -0.55 * side), 5)
	else:
		_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.84, -0.09), cloth, Vector3(0.18, 0.0, 0.0), 8)
	_b_bevel(body, Vector3(0.245, 0.055, 0.22), Vector3(0.0, 1.64, 0.02), cloth.darkened(0.06), 0.018)
	_b_box(body, Vector3(0.21, 0.13, 0.05), Vector3(0.0, 1.70, 0.10), Color(0.08, 0.08, 0.10))
	_eyes(glow, s, accent)
	# Нимб/свет над головой.
	var halo_r := 0.18 if detail == "veil" else 0.15
	_b_ring(glow, halo_r, Vector3(0.0, 1.95, 0.0), glowc, Vector3(1.0, 0.35, 1.0), 0.020)
	if detail == "veil":
		# Белая вуаль поверх капюшона.
		_b_bevel(body, Vector3(0.24, 0.30, 0.03), Vector3(0.0, 1.62, -0.16), Color(0.96, 0.95, 0.92), 0.012)
		_b_box(body, Vector3(0.26, 0.04, 0.035), Vector3(0.0, 1.78, -0.15), trim)
	# Плащ с кромкой и подкладкой.
	_cloak_volume(cloak, 0.60, 1.00, cape, trim, 4, 0.07, 0.12, 0.0, cape.darkened(0.22))
	match String(s.get("weapon", "staff")):
		"lamp_staff":
			_weapon_lamp_staff(wr, wr_glow, trim, glowc)
		"scythe":
			_weapon_scythe(wr, cloth2.lightened(0.30), trim, accent)
		_:
			_weapon_staff(wr, wr_glow)


static func _build_grom(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var hair := _pc(pal, "hair")
	var accent := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	var glowc := _pc(pal, "glowc")
	# Броня с золотыми/стальными пластинами, светлые волосы, рогатый шлем.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.16, 0.06, 0.20), Vector3(0.26 * side, 1.50, 0.0), trim)
		_b_box(body, Vector3(0.20, 0.20, 0.05), Vector3(0.13 * side, 1.33, 0.16), trim)
		_b_box(body, Vector3(0.14, 0.16, 0.24), Vector3(0.17 * side, 0.86, 0.02), cloth2)
	_b_box(body, Vector3(0.36, 0.08, 0.31), Vector3(0.0, 1.06, 0.0), trim)
	_b_bevel(body, Vector3(0.24, 0.12, 0.24), Vector3(0.0, 1.82, -0.01), hair, 0.038)
	_b_bevel(body, Vector3(0.26, 0.045, 0.26), Vector3(0.0, 1.755, -0.01), trim.darkened(0.15), 0.016)
	for side in [-1.0, 1.0]:
		_b_cone(body, 0.05, 0.34, Vector3(0.17 * side, 1.90, -0.02), hair.darkened(0.04), Vector3(0.0, 0.0, -0.5 * side), 6)
		_b_cone(body, 0.075, 0.34, Vector3(0.24 * side, 1.78, 0.02), hair.darkened(0.10), Vector3(0.0, 0.0, -0.85 * side), 7)
	if detail == "crown":
		for i in 3:
			_b_cone(body, 0.028, 0.16 + 0.04 * float(i % 2), Vector3(-0.06 + 0.06 * float(i), 1.95, 0.0), trim, Vector3.ZERO, 5)
	if detail == "ember":
		# Раскалённые трещины на груди и плечах (emissive).
		_b_seg(glow, Vector3(-0.12, 1.42, 0.20), Vector3(-0.02, 1.30, 0.20), 0.022, glowc)
		_b_seg(glow, Vector3(-0.02, 1.30, 0.20), Vector3(0.09, 1.36, 0.20), 0.018, glowc)
		_b_seg(glow, Vector3(0.05, 1.22, 0.19), Vector3(0.14, 1.08, 0.19), 0.016, glowc)
	_eyes(glow, s, accent)
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.25, 0.13, 0.29), Vector3(0.0, -0.01, 0.0), cloth, 0.030)
		_b_bevel(br, Vector3(0.27, 0.05, 0.30), Vector3(0.0, 0.06, 0.0), trim, 0.016)
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.16, 0.16, 0.17), Vector3(0.0, -0.15, 0.012), cloth2, 0.026)
		_b_bevel(br, Vector3(0.17, 0.04, 0.18), Vector3(0.0, -0.24, 0.012), trim, 0.014)
	# Короткая медвежья накидка на плечах.
	_cloak_volume(cloak, 0.62, 0.58, cape, trim, 3, 0.075, 0.10)
	match String(s.get("weapon", "axe")):
		"giant_axe":
			_weapon_double_axe(wr, cloth.lightened(0.30), trim, cloth2)
		"forge_hammer":
			_weapon_forge_hammer(wr, wr_glow, cloth.lightened(0.35), trim, glowc)
		_:
			# Огромный топор: клин сужается к лезвию, кромка — отдельная фаска.
			_b_cyl(wr, 0.050, 0.060, 1.02, Vector3(0.0, -0.10, 0.0), Color(0.32, 0.23, 0.16), Vector3.ZERO, 7)
			_b_prism(wr, Vector2(0.42, 0.10), Vector2(0.11, 0.05), 0.30, Vector3(0.19, -0.66, 0.0), cloth.lightened(0.30), 0.26, Vector3(0.0, 0.0, -PI * 0.5))
			_b_bevel(wr, Vector3(0.035, 0.44, 0.065), Vector3(0.355, -0.66, 0.0), trim, 0.012)
			_b_cone(wr, 0.09, 0.22, Vector3(-0.06, -0.70, 0.0), cloth2.lightened(0.16), Vector3(0.0, 0.0, PI * 0.5), 6)
			_b_box(wr, Vector3(0.10, 0.16, 0.10), Vector3(0.0, -0.88, 0.0), trim)


static func _build_ten(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var cape := _pc(pal, "cape")
	var accent := _pc(pal, "accent")
	# Капюшон, маска, шнуры.
	_b_cone(body, 0.18, 0.34, Vector3(0.0, 1.85, -0.10), cloth, Vector3(0.20, 0.0, 0.0), 8)
	_b_bevel(body, Vector3(0.245, 0.055, 0.22), Vector3(0.0, 1.64, 0.01), cloth.darkened(0.05), 0.018)
	_b_bevel(body, Vector3(0.21, 0.14, 0.05), Vector3(0.0, 1.69, 0.10), Color(0.07, 0.07, 0.09), 0.012)
	if detail == "bone_mask":
		# Костяная маска с рожками.
		_b_bevel(body, Vector3(0.20, 0.15, 0.045), Vector3(0.0, 1.71, 0.125), trim, 0.014)
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.026, 0.14, Vector3(0.09 * side, 1.83, 0.06), trim, Vector3(0.0, 0.0, -0.45 * side), 5)
			_b_box(body, Vector3(0.03, 0.06, 0.02), Vector3(0.06 * side, 1.69, 0.15), cloth2)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.03, 0.34, 0.03), Vector3(0.10 * side, 1.34, 0.15), accent, Vector3(0.0, 0.0, 0.30 * side))
		_b_bevel(body, Vector3(0.07, 0.15, 0.21), Vector3(0.22 * side, 1.48, 0.0), cloth2, 0.016)
	_b_box(body, Vector3(0.30, 0.04, 0.28), Vector3(0.0, 1.06, 0.0), trim)
	_eyes(glow, s, accent)
	if detail == "wraps":
		# Багровые обмотки на предплечьях.
		for br in [arm_low_l, arm_low_r]:
			for i in 3:
				_b_cyl(br, 0.066, 0.066, 0.030, Vector3(0.0, -0.06 - 0.06 * float(i), 0.01), accent, Vector3.ZERO, 7)
	# Рваный длинный плащ с подкладкой.
	_cloak_volume(cloak, 0.62, 1.10, cape, trim, 4, 0.07, 0.16, 0.0, cape.lightened(0.10))
	_b_bevel(cloak, Vector3(0.12, 0.26, 0.055), Vector3(-0.26, -1.02, 0.01), accent, 0.012, Vector3(0.0, 0.0, 0.14))
	_b_bevel(cloak, Vector3(0.10, 0.20, 0.055), Vector3(0.28, -0.98, 0.01), accent, 0.010, Vector3(0.0, 0.0, -0.12))
	match String(s.get("weapon", "blades")):
		"daggers":
			_weapon_short_blade(wr, trim)
			_weapon_short_blade(wl, trim)
		"claws":
			_weapon_claws(wr, accent, trim)
			_weapon_claws(wl, accent, trim)
		_:
			_weapon_blade(wr, 0.40, 0.52)
			_weapon_blade(wl, 0.40, 0.52)


static func _build_varg(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var hair := _pc(pal, "hair")
	var cape := _pc(pal, "cape")
	var accent := _pc(pal, "accent")
	# Железная броня, заклёпки, шрам/повязка, механическое предплечье.
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.20, 0.22, 0.06), Vector3(0.13 * side, 1.34, 0.16), cloth, 0.024, Vector3(0.0, 0.0, 0.10 * side))
		_b_box(body, Vector3(0.05, 0.30, 0.05), Vector3(0.20 * side, 1.22, 0.14), cloth2)
		for i in 2:
			_b_sphere(body, 0.014, Vector3(0.09 * side + 0.05 * float(i), 1.45, 0.19), trim, 5)
	_b_bevel(body, Vector3(0.36, 0.07, 0.30), Vector3(0.0, 1.06, 0.0), cloth2, 0.016)
	if detail == "helm":
		# Рогатый шлем с нащёчниками.
		_b_bevel(body, Vector3(0.25, 0.15, 0.25), Vector3(0.0, 1.80, -0.02), cloth, 0.038)
		_b_bevel(body, Vector3(0.26, 0.045, 0.26), Vector3(0.0, 1.73, -0.01), trim, 0.016)
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.05, 0.30, Vector3(0.15 * side, 1.92, 0.0), trim, Vector3(0.0, 0.0, -0.55 * side), 6)
			_b_bevel(body, Vector3(0.05, 0.12, 0.14), Vector3(0.13 * side, 1.70, 0.05), trim.darkened(0.12), 0.012)
	else:
		# Тёмные волосы и один глаз (правый закрыт повязкой).
		_b_bevel(body, Vector3(0.24, 0.12, 0.24), Vector3(0.0, 1.81, -0.03), hair, 0.032)
		for i in 4:
			_b_cone(body, 0.045, 0.20, Vector3(-0.09 + 0.06 * float(i), 1.88, -0.05), hair.lightened(0.10), Vector3(-0.25, 0.0, 0.18 * float(i - 2)), 5)
		_b_bevel(body, Vector3(0.14, 0.05, 0.04), Vector3(0.055, 1.73, 0.135), _shade(0.06), 0.012, Vector3(0.0, 0.0, 0.20))
	if detail == "bone":
		# Костяные пластины и шипы.
		for side in [-1.0, 1.0]:
			_b_bevel(body, Vector3(0.16, 0.07, 0.24), Vector3(0.24 * side, 1.50, 0.0), trim, 0.018)
			_b_cone(body, 0.035, 0.22, Vector3(0.28 * side, 1.62, -0.02), trim, Vector3(0.0, 0.0, -0.4 * side), 5)
		_b_bevel(body, Vector3(0.16, 0.30, 0.05), Vector3(0.0, 1.28, 0.19), trim, 0.016)
	_eyes(glow, s, accent, true)
	# Гигантский двуручный меч за спиной: длиннее роста.
	_b_bevel(body, Vector3(0.10, 1.86, 0.05), Vector3(-0.17, 1.42, -0.27), cloth2.lightened(0.20), 0.020, Vector3(0.10, 0.0, 0.26))
	_b_box(body, Vector3(0.16, 1.80, 0.02), Vector3(-0.19, 1.42, -0.30), trim, Vector3(0.10, 0.0, 0.26))
	_b_box(body, Vector3(0.40, 0.07, 0.08), Vector3(-0.40, 1.97, -0.25), trim, Vector3(0.10, 0.0, 0.26))
	_b_cyl(body, 0.032, 0.038, 0.42, Vector3(0.02, 0.42, -0.30), Color(0.18, 0.15, 0.14), Vector3(0.10, 0.0, 0.26), 6)
	# Механическое левое предплечье: сегменты и заклёпки (двигается с ElbowL).
	_b_bevel(arm_low_l, Vector3(0.15, 0.20, 0.16), Vector3(0.0, -0.14, 0.02), cloth.lightened(0.20), 0.024)
	for i in 3:
		_b_cyl(arm_low_l, 0.078, 0.078, 0.032, Vector3(0.0, -0.02 - 0.07 * float(i), 0.02), cloth2, Vector3.ZERO, 7)
	for i in 3:
		_b_sphere(arm_low_l, 0.012, Vector3(-0.06 + 0.06 * float(i), -0.22, 0.10), trim, 5)
	# Рваный плащ из полос.
	_cloak_volume(cloak, 0.56, 0.80, cape, trim, 5, 0.06, 0.22, 0.0, cape.lightened(0.04))
	# В руке — тяжёлый меч, наклонённый вперёд, чтобы не резать землю.
	match String(s.get("weapon", "blade")):
		"greatsword":
			_weapon_greatsword(wr, trim, cloth2, 1.28)
		"cleaver":
			_weapon_cleaver(wr, trim, cloth2)
		_:
			_weapon_blade(wr, 0.55, 0.85)


static func _build_tkach(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var red := _pc(pal, "cloth")
	var blue := _pc(pal, "cloth2")
	var ink := _pc(pal, "ink")
	var trim := _pc(pal, "trim")
	var glowc := _pc(pal, "glowc")
	var cape := _pc(pal, "cape")
	# Панели костюма.
	_b_box(body, Vector3(0.42, 0.34, 0.05), Vector3(0.0, 1.33, 0.16), red)
	_b_bevel(body, Vector3(0.20, 0.34, 0.27), Vector3(0.0, 1.33, 0.0), red, 0.035)
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.13, 0.38, 0.29), Vector3(0.20 * side, 1.27, 0.0), blue, 0.028)
		_b_bevel(body, Vector3(0.16, 0.22, 0.24), Vector3(0.17 * side, 0.94, 0.01), blue, 0.024)
	# Паутина: вертикали, горизонтали, диагонали (только вершинный цвет).
	for i in 3:
		_b_box(body, Vector3(0.008, 0.30, 0.015), Vector3(-0.11 + 0.11 * float(i), 1.33, 0.190), ink)
	for i in 2:
		_b_box(body, Vector3(0.34, 0.008, 0.015), Vector3(0.0, 1.24 + 0.17 * float(i), 0.190), ink)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.008, 0.24, 0.015), Vector3(0.10 * side, 1.34, 0.190), ink, Vector3(0.0, 0.0, 0.70 * side))
	# Маска/капюшон и паутина на голове.
	if detail == "hood":
		_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.86, -0.09), blue, Vector3(0.18, 0.0, 0.0), 8)
		_b_bevel(body, Vector3(0.25, 0.055, 0.23), Vector3(0.0, 1.65, 0.02), blue.darkened(0.06), 0.018)
	else:
		_b_bevel(body, Vector3(0.245, 0.15, 0.245), Vector3(0.0, 1.80, -0.01), red, 0.036)
	for i in 2:
		_b_box(body, Vector3(0.19, 0.007, 0.012), Vector3(0.0, 1.74 + 0.05 * float(i), 0.130), ink)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.007, 0.09, 0.012), Vector3(0.055 * side, 1.76, 0.130), ink)
		# Чёрные оправы больших линз.
		_b_box(body, Vector3(0.105, 0.078, 0.025), Vector3(0.058 * side, 1.715, 0.130), ink, Vector3(0.0, 0.0, 0.18 * side))
		_b_sphere(glow, 0.034, Vector3(0.058 * side, 1.715, 0.148), glowc.lightened(0.35), 7)
	# Эмблема-паук на груди.
	_b_sphere(body, 0.022, Vector3(0.0, 1.34, 0.196), ink, 6)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.007, 0.09, 0.012), Vector3(0.035 * side, 1.34, 0.196), ink, Vector3(0.0, 0.0, 0.9 * side))
		_b_box(body, Vector3(0.007, 0.07, 0.012), Vector3(0.030 * side, 1.31, 0.196), ink, Vector3(0.0, 0.0, -0.9 * side))
	# Веб-шутеры на запястьях.
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.10, 0.07, 0.11), Vector3(0.0, -0.25, 0.03), trim, 0.016)
		_b_bevel(br, Vector3(0.04, 0.04, 0.08), Vector3(0.0, -0.29, 0.09), trim.lightened(0.20), 0.010)
		_b_cyl(br, 0.020, 0.020, 0.05, Vector3(0.0, -0.30, 0.13), glowc, Vector3(PI * 0.5, 0.0, 0.0), 5)
	if detail == "hood_cape":
		_cloak_volume(cloak, 0.56, 0.82, cape, trim, 3, 0.065, 0.12)
	else:
		# Короткая накидка-паутинка на плечах.
		_cloak_volume(cloak, 0.46, 0.42, cape, trim, 2, 0.05, 0.10)
	match String(s.get("weapon", "whip")):
		"gold_whip":
			_weapon_web_flail(wr, trim, glowc)
		"web_pair":
			_weapon_web_blade(wr, trim, glowc)
			_weapon_web_blade(wl, trim, glowc)
		_:
			_weapon_web_whip(wr, Color(0.86, 0.93, 1.0), Color(0.55, 0.80, 1.0))


static func _build_bagram(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var burgundy := _pc(pal, "cloth")
	var burgundy_dark := _pc(pal, "cloth2")
	var gold := _pc(pal, "trim")
	var hair := _pc(pal, "hair")
	var accent := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	# Камзол: плиты, лацканы и пуговицы.
	_b_bevel(body, Vector3(0.46, 0.36, 0.32), Vector3(0.0, 1.30, 0.0), burgundy, 0.045)
	_b_bevel(body, Vector3(0.40, 0.18, 0.05), Vector3(0.0, 1.32, 0.17), burgundy_dark, 0.016)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.07, 0.30, 0.05), Vector3(0.12 * side, 1.34, 0.175), gold, Vector3(0.0, 0.0, 0.18 * side))
		_b_bevel(body, Vector3(0.16, 0.06, 0.28), Vector3(0.30 * side, 1.49, 0.0), gold, 0.018, Vector3(0.0, 0.0, 0.22 * side))
		# Кровавые шипы на плечах.
		_b_cone(body, 0.028, 0.18, Vector3(0.30 * side, 1.55, 0.0), accent, Vector3(0.0, 0.0, -0.45 * side), 5)
	for i in 3:
		_b_sphere(body, 0.014, Vector3(0.0, 1.18 + 0.08 * float(i), 0.186), gold, 5)
	_b_bevel(body, Vector3(0.36, 0.08, 0.30), Vector3(0.0, 1.06, 0.0), burgundy_dark, 0.018)
	# Высокий воротник.
	_b_bevel(body, Vector3(0.30, 0.14, 0.08), Vector3(0.0, 1.61, -0.07), burgundy, 0.020, Vector3(-0.12, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.06, 0.20, 0.10), Vector3(0.13 * side, 1.59, -0.02), burgundy, 0.014, Vector3(0.0, 0.0, -0.22 * side))
	# Волосы: гладкая шапка и пряди назад.
	_b_bevel(body, Vector3(0.25, 0.14, 0.25), Vector3(0.0, 1.82, -0.02), hair, 0.036)
	for i in 3:
		_b_cone(body, 0.045, 0.26, Vector3(-0.08 + 0.08 * float(i), 1.86, -0.10), hair, Vector3(2.45, 0.0, 0.12 * float(i - 1)), 6)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.18, 0.08), Vector3(0.13 * side, 1.76, 0.02), hair, Vector3(0.0, 0.0, -0.18 * side))
	if detail == "crown_cape":
		# Золотой венец.
		for i in 3:
			_b_cone(body, 0.022, 0.13 + 0.03 * float(i % 2), Vector3(-0.055 + 0.055 * float(i), 1.94, 0.02), gold, Vector3.ZERO, 5)
		_b_box(body, Vector3(0.26, 0.03, 0.26), Vector3(0.0, 1.90, -0.01), gold)
	# Жёлтые глаза и клыки (лицо не рисуем).
	_eyes(glow, s, accent)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.016, 0.045, 0.02), Vector3(0.024 * side, 1.625, 0.135), Color(0.96, 0.95, 0.90))
	_b_sphere(glow, 0.018, Vector3(0.0, 1.51, 0.165), accent, 6)
	# Тонкие длинные пальцы.
	for br in [arm_low_l, arm_low_r]:
		for i in 3:
			_b_box(br, Vector3(0.013, 0.09, 0.013), Vector3(-0.022 + 0.022 * float(i), -0.375, 0.028), Color(0.94, 0.92, 0.90))
	# Плащ с бордовой подкладкой.
	_cloak_volume(cloak, 0.58, 0.84, cape, gold, 3, 0.065, 0.10, 0.0, burgundy_dark)
	if detail == "wings":
		# Перепончатые крылья (часть плаща — качаются вместе с ним).
		for side in [-1.0, 1.0]:
			_b_bevel(cloak, Vector3(0.05, 0.62, 0.34), Vector3(0.30 * side, -0.08, -0.16), burgundy_dark, 0.014, Vector3(0.0, 0.0, 0.45 * side))
			_b_bevel(cloak, Vector3(0.04, 0.42, 0.26), Vector3(0.40 * side, -0.34, -0.18), cape, 0.012, Vector3(0.0, 0.0, 0.70 * side))
	match String(s.get("weapon", "claw")):
		"gold_claws":
			_weapon_gold_claw(wr, gold, accent)
		"scythe":
			_weapon_scythe(wr, gold, burgundy_dark, accent)
		_:
			_weapon_claw(wr)


static func _build_zvezdny(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var gold := _pc(pal, "trim")
	var accent := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	var violet := _pc(pal, "wisp")
	var gold_ghost := _pc(pal, "wisp_trim")
	# Камзол и цепь на вороте.
	_b_bevel(body, Vector3(0.46, 0.38, 0.31), Vector3(0.0, 1.30, 0.0), cloth, 0.045)
	_b_bevel(body, Vector3(0.42, 0.16, 0.05), Vector3(0.0, 1.38, 0.17), cloth2, 0.016)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.06, 0.22, 0.05), Vector3(0.13 * side, 1.36, 0.18), gold, Vector3(0.0, 0.0, 0.20 * side))
	for i in 5:
		_b_sphere(body, 0.014, Vector3(-0.12 + 0.06 * float(i), 1.47 - 0.01 * float(abs(i - 2)), 0.210), gold, 5)
	# Головной убор / венец.
	_b_bevel(body, Vector3(0.245, 0.12, 0.245), Vector3(0.0, 1.80, -0.01), cloth, 0.034)
	_b_bevel(body, Vector3(0.255, 0.035, 0.255), Vector3(0.0, 1.755, -0.01), gold, 0.012)
	if detail == "crown_cape":
		for i in 3:
			_b_cone(body, 0.020, 0.12, Vector3(-0.05 + 0.05 * float(i), 1.90, 0.02), gold, Vector3.ZERO, 5)
	else:
		_b_box(body, Vector3(0.27, 0.035, 0.13), Vector3(0.0, 1.755, 0.10), cloth2, Vector3(-0.18, 0.0, 0.0))
	_eyes(glow, s, accent)
	# Мощные плечи.
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.20, 0.10, 0.26), Vector3(0.0, 0.0, 0.0), cloth, 0.026)
		_b_bevel(br, Vector3(0.21, 0.035, 0.27), Vector3(0.0, 0.055, 0.0), gold, 0.012)
	if detail == "crown_cape" or detail == "cape":
		_cloak_volume(cloak, 0.54, 0.88, cape, gold, 3, 0.065, 0.10)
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
	match String(s.get("weapon", "fists")):
		"stand_blade":
			_weapon_stand_blade(wr, wr_glow, cloth2, gold, accent)
		"stand_fists":
			_weapon_stand_fist(wr, wr_glow, accent, gold, 1.25, true)
		_:
			# Кулак-накладка в правой руке (стенд бьёт вместе с ним).
			_b_box(wr, Vector3(0.19, 0.17, 0.20), Vector3(0.0, -0.02, 0.04), accent)
			_b_box(wr, Vector3(0.20, 0.05, 0.21), Vector3(0.0, 0.05, 0.04), gold)


static func _build_assassin(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var white := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var red := _pc(pal, "accent")
	var leather := _pc(pal, "trim")
	var cape := _pc(pal, "cape")
	var glowc := _pc(pal, "glowc")
	# Роба и кушак.
	_b_bevel(body, Vector3(0.46, 0.36, 0.29), Vector3(0.0, 1.30, 0.0), white, 0.045)
	_b_bevel(body, Vector3(0.30, 0.30, 0.05), Vector3(0.0, 1.32, 0.16), cloth2, 0.016)
	_b_bevel(body, Vector3(0.38, 0.08, 0.30), Vector3(0.0, 1.05, 0.0), red, 0.018)
	_b_box(body, Vector3(0.20, 0.11, 0.05), Vector3(-0.10, 1.05, 0.16), red, Vector3(0.0, 0.0, 0.25))
	# Упряжь и сумки.
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.055, 0.32, 0.05), Vector3(0.12 * side, 1.30, 0.18), leather, Vector3(0.0, 0.0, 0.48 * side))
		_b_bevel(body, Vector3(0.14, 0.15, 0.10), Vector3(0.20 * side, 0.94, 0.07), leather, 0.018)
	_b_box(body, Vector3(0.36, 0.05, 0.29), Vector3(0.0, 0.99, 0.0), leather)
	# Капюшон, тень лица, подкладка.
	_b_cone(body, 0.20, 0.38, Vector3(0.0, 1.86, -0.10), white, Vector3(0.18, 0.0, 0.0), 8)
	_b_bevel(body, Vector3(0.26, 0.055, 0.23), Vector3(0.0, 1.63, 0.02), white.darkened(0.06), 0.018)
	_b_bevel(body, Vector3(0.22, 0.14, 0.05), Vector3(0.0, 1.69, 0.10), _shade(0.08), 0.012)
	_b_box(body, Vector3(0.23, 0.04, 0.055), Vector3(0.0, 1.63, 0.105), red)
	if detail == "gold_hood":
		# Парадная золотая кромка капюшона.
		_b_box(body, Vector3(0.22, 0.035, 0.055), Vector3(0.0, 1.79, 0.11), leather)
		_b_cone(body, 0.026, 0.14, Vector3(0.0, 1.99, -0.10), leather, Vector3(0.0, 0.0, 0.0), 5)
	elif detail == "mask":
		# Гладкая маска с прорезью.
		_b_bevel(body, Vector3(0.20, 0.16, 0.06), Vector3(0.0, 1.70, 0.11), cloth2, 0.020)
		_b_box(body, Vector3(0.16, 0.025, 0.02), Vector3(0.0, 1.72, 0.142), red)
	_eyes(glow, s, glowc)
	# Наручи со скрытыми клинками в запястьях.
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.12, 0.13, 0.14), Vector3(0.0, -0.23, 0.02), leather, 0.022)
		_b_bevel(br, Vector3(0.05, 0.05, 0.05), Vector3(0.0, -0.27, 0.08), leather.lightened(0.25), 0.010)
	# Плащ с подкладкой (асимметричный).
	_cloak_volume(cloak, 0.44, 0.66, cape, leather, 3, 0.06, 0.08, -0.06, red)
	if detail == "gold_hood":
		_b_bevel(cloak, Vector3(0.46, 0.90, 0.05), Vector3(0.06, -0.44, 0.04), cloth2, 0.022, Vector3(0.0, 0.0, -0.04))
	match String(s.get("weapon", "hidden")):
		"long_dagger":
			_weapon_long_dagger(wr, leather, cloth2)
			_weapon_hidden_blade(wl, leather, red)
		"crossbow":
			_weapon_crossbow(wr, cloth2, leather, red)
		_:
			_weapon_hidden_blade(wr)
			_weapon_hidden_blade(wl)


static func _build_lis(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var orange := _pc(pal, "cloth")
	var black := _pc(pal, "cloth2")
	var hair := _pc(pal, "hair")
	var trim := _pc(pal, "trim")
	var energy := _pc(pal, "accent")
	var cape := _pc(pal, "cape")
	# Куртка с контрастными панелями и молнией.
	_b_bevel(body, Vector3(0.44, 0.38, 0.30), Vector3(0.0, 1.30, 0.0), orange, 0.045)
	_b_bevel(body, Vector3(0.42, 0.10, 0.05), Vector3(0.0, 1.40, 0.17), black, 0.016)
	_b_box(body, Vector3(0.04, 0.36, 0.05), Vector3(0.0, 1.30, 0.18), black)
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.14, 0.16, 0.28), Vector3(0.18 * side, 1.45, -0.01), black, 0.028)
		_b_bevel(body, Vector3(0.13, 0.14, 0.25), Vector3(0.18 * side, 0.94, 0.01), black, 0.026)
	_b_bevel(body, Vector3(0.34, 0.06, 0.29), Vector3(0.0, 1.03, 0.0), trim, 0.016)
	if detail == "anbu":
		# Маска АНБУ с прорезями и капюшон.
		_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.86, -0.09), black, Vector3(0.18, 0.0, 0.0), 8)
		_b_bevel(body, Vector3(0.20, 0.15, 0.05), Vector3(0.0, 1.70, 0.11), Color(0.92, 0.93, 0.95), 0.020)
		_b_box(glow, Vector3(0.14, 0.025, 0.02), Vector3(0.0, 1.73, 0.14), energy)
		_b_box(body, Vector3(0.03, 0.06, 0.02), Vector3(0.0, 1.66, 0.14), black)
	elif detail == "moon_hood":
		_b_cone(body, 0.20, 0.36, Vector3(0.0, 1.86, -0.09), black, Vector3(0.18, 0.0, 0.0), 8)
		_b_bevel(body, Vector3(0.24, 0.055, 0.22), Vector3(0.0, 1.65, 0.01), black.darkened(0.05), 0.018)
		_b_bevel(body, Vector3(0.22, 0.14, 0.05), Vector3(0.0, 1.69, 0.10), Color(0.06, 0.06, 0.10), 0.012)
		_b_ring(body, 0.07, Vector3(0.0, 1.95, -0.04), orange, Vector3(1.0, 0.6, 1.0), 0.010)
	else:
		# Торчащие волосы и повязка на лбу.
		_b_bevel(body, Vector3(0.24, 0.13, 0.24), Vector3(0.0, 1.81, -0.02), hair, 0.034)
		for i in 5:
			_b_cone(body, 0.040, 0.25 + 0.04 * float(i % 3), Vector3(-0.11 + 0.055 * float(i), 1.89, -0.04 + 0.02 * float(i % 2)), hair, Vector3(-0.20, 0.0, -0.55 + 0.28 * float(i)), 5)
		_b_box(body, Vector3(0.255, 0.045, 0.245), Vector3(0.0, 1.765, -0.01), trim)
		_b_box(body, Vector3(0.10, 0.075, 0.02), Vector3(0.0, 1.765, 0.128), trim.lightened(0.20))
	_eyes(glow, s, energy)
	# Штаны и полосы на ногах.
	_b_bevel(leg_up, Vector3(0.17, 0.24, 0.17), Vector3(0.0, -0.18, 0.0), black, 0.028)
	_b_box(leg_up, Vector3(0.02, 0.22, 0.10), Vector3(0.0, -0.17, 0.075), orange)
	_b_bevel(leg_low, Vector3(0.14, 0.28, 0.14), Vector3(0.0, -0.18, 0.005), black, 0.026)
	_b_box(leg_low, Vector3(0.04, 0.17, 0.02), Vector3(0.0, -0.15, 0.075), orange)
	_b_bevel(leg_low, Vector3(0.13, 0.05, 0.13), Vector3(0.0, -0.34, 0.01), trim.darkened(0.25), 0.014)
	# Обмотки и наплечники.
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.14, 0.07, 0.145), Vector3(0.0, -0.20, 0.01), black, 0.016)
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.12, 0.06, 0.125), Vector3(0.0, -0.26, 0.02), black, 0.014)
		_b_box(br, Vector3(0.035, 0.16, 0.02), Vector3(0.0, -0.14, 0.075), orange)
	# Сумка с кунаями на поясе.
	_b_bevel(body, Vector3(0.14, 0.14, 0.10), Vector3(0.20, 0.93, 0.06), black, 0.018)
	for i in 3:
		_b_cyl(body, 0.008, 0.008, 0.10, Vector3(0.16 + 0.035 * float(i), 1.03, 0.07), trim, Vector3(0.0, 0.0, 0.12 * float(i - 1)), 5)
	if detail == "anbu":
		# Плащ АНБУ.
		_cloak_volume(cloak, 0.56, 0.90, cape, trim, 3, 0.065, 0.12)
	match String(s.get("weapon", "kunai")):
		"twin_kunai":
			_weapon_kunai(wr, trim, energy)
			_weapon_kunai(wl, trim, energy)
		"moon_pair":
			_weapon_moon_blade(wr, wr_glow, trim, energy)
			_weapon_moon_blade(wl, _batch(), trim, energy)
		_:
			# Энергетический шар в правой руке (emissive) + фокус-кольцо на кисти.
			_b_box(wr, Vector3(0.10, 0.06, 0.10), Vector3(0.0, -0.02, 0.04), trim)
			_b_ring(wr, 0.055, Vector3(0.0, -0.02, 0.07), energy, Vector3(1.0, 0.6, 1.0), 0.010)
			_weapon_kunai(wl, trim, energy)
			_b_sphere(wr_glow, 0.085, Vector3(0.0, -0.03, 0.20), energy, 9)
			_b_sphere(wr_glow, 0.050, Vector3(0.0, -0.03, 0.20), energy.lightened(0.45), 8)
			_b_ring(wr_glow, 0.115, Vector3(0.0, -0.03, 0.20), energy, Vector3(1.0, 0.45, 1.0), 0.014)


static func _build_zhalo(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var accent := _pc(pal, "accent")
	var glowc := _pc(pal, "glowc")
	var cape := _pc(pal, "cape")
	# Жёлто-чёрный костюм: панели, диагональный ремень, пояс.
	_b_bevel(body, Vector3(0.42, 0.34, 0.29), Vector3(0.0, 1.30, 0.0), cloth, 0.045)
	_b_bevel(body, Vector3(0.38, 0.16, 0.05), Vector3(0.0, 1.36, 0.17), cloth2, 0.016)
	_b_bevel(body, Vector3(0.30, 0.22, 0.30), Vector3(0.0, 0.98, 0.0), cloth2, 0.032)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.34, 0.05), Vector3(0.10 * side, 1.31, 0.17), trim, Vector3(0.0, 0.0, 0.38 * side))
	_b_bevel(body, Vector3(0.34, 0.06, 0.30), Vector3(0.0, 1.04, 0.0), trim, 0.016)
	_b_box(body, Vector3(0.10, 0.08, 0.05), Vector3(0.0, 1.04, 0.17), accent)
	# Наплечники с огненной кромкой.
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.19, 0.10, 0.25), Vector3(0.0, 0.0, 0.0), cloth2, 0.026)
		_b_bevel(br, Vector3(0.20, 0.035, 0.26), Vector3(0.0, 0.065, 0.0), trim, 0.012)
		_b_cone(glow, 0.022, 0.11, Vector3(0.0, 0.10, 0.06), glowc, Vector3(-0.3, 0.0, 0.0), 5)
	# Обмотки на предплечьях.
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.13, 0.16, 0.14), Vector3(0.0, -0.15, 0.01), cloth2, 0.024)
		_b_bevel(br, Vector3(0.135, 0.03, 0.145), Vector3(0.0, -0.22, 0.01), accent, 0.010)
	# Маска с прорезями (лицо не рисуем).
	_b_cone(body, 0.19, 0.30, Vector3(0.0, 1.86, -0.08), cloth, Vector3(0.20, 0.0, 0.0), 8)
	_b_bevel(body, Vector3(0.25, 0.055, 0.23), Vector3(0.0, 1.64, 0.02), cloth.darkened(0.05), 0.018)
	_b_bevel(body, Vector3(0.21, 0.17, 0.06), Vector3(0.0, 1.69, 0.105), Color(0.06, 0.06, 0.07), 0.018)
	_b_box(glow, Vector3(0.15, 0.022, 0.02), Vector3(0.0, 1.735, 0.138), glowc, Vector3(0.0, 0.0, 0.10))
	_b_box(glow, Vector3(0.13, 0.016, 0.02), Vector3(0.0, 1.695, 0.138), accent, Vector3(0.0, 0.0, -0.10))
	if detail == "horns":
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.030, 0.24, Vector3(0.10 * side, 1.94, 0.0), trim, Vector3(0.0, 0.0, -0.60 * side), 5)
		_b_box(body, Vector3(0.23, 0.035, 0.24), Vector3(0.0, 1.80, 0.0), trim)
	_eyes(glow, s, glowc)
	# Плащ-пепел.
	if detail == "ash_cape":
		_cloak_volume(cloak, 0.54, 0.92, cape, trim, 4, 0.065, 0.16, 0.0, cape.lightened(0.08))
	match String(s.get("weapon", "harpoon")):
		"long_harpoon":
			_weapon_trident(wr, trim, cloth2, accent)
		"chain_hook":
			_weapon_chain_hook(wr, trim, cloth2, glowc)
		_:
			_weapon_harpoon(wr, trim, cloth2, accent, 0.86)


static func _build_milost(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var accent := _pc(pal, "accent")
	var glowc := _pc(pal, "glowc")
	var cape := _pc(pal, "cape")
	# Броня: нагрудник, юбка из пластин, пояс.
	_b_bevel(body, Vector3(0.44, 0.34, 0.30), Vector3(0.0, 1.32, 0.0), cloth, 0.045)
	_b_bevel(body, Vector3(0.34, 0.24, 0.05), Vector3(0.0, 1.34, 0.165), cloth2, 0.016)
	_b_bevel(body, Vector3(0.20, 0.09, 0.05), Vector3(0.0, 1.24, 0.175), trim, 0.014)
	_b_cyl(body, 0.19, 0.29, 0.34, Vector3(0.0, 0.86, 0.0), cloth, Vector3.ZERO, 8)
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.13, 0.30, 0.05), Vector3(0.15 * side, 0.82, 0.16), cloth2, 0.014, Vector3(0.0, 0.0, -0.10 * side))
	_b_bevel(body, Vector3(0.34, 0.06, 0.31), Vector3(0.0, 1.06, 0.0), trim, 0.016)
	# Наплечники и наручи.
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.21, 0.11, 0.27), Vector3(0.0, 0.0, 0.0), cloth, 0.028)
		_b_bevel(br, Vector3(0.23, 0.04, 0.28), Vector3(0.0, 0.065, 0.0), trim, 0.012)
		_b_cone(br, 0.035, 0.14, Vector3(0.0, 0.12, 0.0), trim, Vector3(0.0, 0.0, 0.0), 5)
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.14, 0.15, 0.15), Vector3(0.0, -0.15, 0.01), cloth2, 0.024)
		_b_bevel(br, Vector3(0.145, 0.035, 0.155), Vector3(0.0, -0.23, 0.01), trim, 0.012)
	# Наколенники.
	for lg in [leg_up]:
		_b_bevel(lg, Vector3(0.15, 0.12, 0.06), Vector3(0.0, -0.34, 0.075), trim, 0.016)
	for lg in [leg_low]:
		_b_bevel(lg, Vector3(0.13, 0.18, 0.06), Vector3(0.0, -0.16, 0.065), cloth2, 0.016)
	# Голова: шлем и маска, только глаза.
	_b_bevel(body, Vector3(0.24, 0.16, 0.24), Vector3(0.0, 1.80, -0.01), cloth, 0.036)
	_b_bevel(body, Vector3(0.25, 0.035, 0.25), Vector3(0.0, 1.735, -0.01), trim, 0.012)
	_b_bevel(body, Vector3(0.21, 0.13, 0.05), Vector3(0.0, 1.70, 0.105), cloth2, 0.016)
	_eyes(glow, s, glowc)
	# Нимб: целый, большой или расколотый.
	if detail == "halo_big":
		_b_ring(glow, 0.27, Vector3(0.0, 1.98, 0.0), glowc, Vector3(1.0, 0.32, 1.0), 0.026)
		_b_ring(glow, 0.19, Vector3(0.0, 1.98, 0.0), glowc.lightened(0.25), Vector3(1.0, 0.32, 1.0), 0.022)
	elif detail == "halo_broken":
		for side in [-1.0, 1.0]:
			_b_box(glow, Vector3(0.16, 0.02, 0.02), Vector3(0.13 * side, 1.97, 0.0), glowc, Vector3(0.0, 0.0, 0.16 * side))
	else:
		_b_ring(glow, 0.20, Vector3(0.0, 1.96, 0.0), glowc, Vector3(1.0, 0.32, 1.0), 0.024)
	# Полупрозрачные крылья (emissive, в glow-меше с alpha).
	for side in [-1.0, 1.0]:
		_b_box(glow, Vector3(0.46, 0.16, 0.05), Vector3(0.34 * side, 1.62, -0.22), Color(glowc.r, glowc.g, glowc.b, 0.42), Vector3(0.0, 0.0, 0.45 * side))
		_b_box(glow, Vector3(0.40, 0.14, 0.05), Vector3(0.46 * side, 1.36, -0.24), Color(glowc.r, glowc.g, glowc.b, 0.34), Vector3(0.0, 0.0, 0.20 * side))
		_b_box(glow, Vector3(0.28, 0.11, 0.05), Vector3(0.40 * side, 1.14, -0.26), Color(glowc.r, glowc.g, glowc.b, 0.28), Vector3(0.0, 0.0, -0.10 * side))
	# Светлый плащ.
	_cloak_volume(cloak, 0.56, 0.92, cape, trim, 3, 0.065, 0.10)
	match String(s.get("weapon", "staff")):
		"censer":
			_weapon_censer(wr, wr_glow, trim, glowc)
		"light_spear":
			_weapon_light_spear(wr, wr_glow, trim, glowc)
		_:
			_weapon_light_staff(wr, wr_glow, trim, glowc)


static func _build_pepel(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var accent := _pc(pal, "accent")
	var hair := _pc(pal, "hair")
	var glowc := _pc(pal, "glowc")
	var cape := _pc(pal, "cape")
	# Пепельная кожа/торс, ремни, татуировка через глаз и тело.
	_b_bevel(body, Vector3(0.46, 0.34, 0.30), Vector3(0.0, 1.30, 0.0), cloth, 0.045)
	_b_bevel(body, Vector3(0.38, 0.16, 0.05), Vector3(0.0, 1.30, 0.16), cloth2, 0.016)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.05, 0.32, 0.05), Vector3(0.11 * side, 1.30, 0.17), cloth2, Vector3(0.0, 0.0, 0.40 * side))
	_b_bevel(body, Vector3(0.34, 0.06, 0.30), Vector3(0.0, 1.05, 0.0), trim, 0.016)
	_b_box(body, Vector3(0.03, 0.30, 0.03), Vector3(0.07, 1.36, 0.19), accent, Vector3(0.0, 0.0, 0.30))
	_b_box(body, Vector3(0.03, 0.18, 0.03), Vector3(-0.10, 1.28, 0.19), accent, Vector3(0.0, 0.0, -0.25))
	# Набедренная юбка из пластин.
	for i in 5:
		var a := -0.5 + 0.25 * float(i)
		_b_bevel(body, Vector3(0.11, 0.34, 0.05), Vector3(0.13 * float(i - 2), 0.80, 0.14 - 0.03 * abs(float(i - 2))), cloth2, 0.014, Vector3(0.0, 0.0, a * 0.35))
	# Шипастые наплечники.
	for br in [arm_up_l, arm_up_r]:
		_b_bevel(br, Vector3(0.24, 0.12, 0.28), Vector3(0.0, -0.01, 0.0), cloth2, 0.030)
		_b_cone(br, 0.045, 0.20, Vector3(0.0, 0.12, -0.02), trim, Vector3(0.0, 0.0, 0.18), 5)
		_b_cone(br, 0.035, 0.15, Vector3(0.08, 0.08, 0.03), trim, Vector3(0.0, 0.0, -0.40), 5)
	for br in [arm_low_l, arm_low_r]:
		_b_bevel(br, Vector3(0.15, 0.16, 0.16), Vector3(0.0, -0.15, 0.01), cloth2, 0.026)
		_b_bevel(br, Vector3(0.155, 0.035, 0.165), Vector3(0.0, -0.23, 0.01), accent, 0.012)
	# Голова: пепельные волосы/шлем.
	if detail == "crest":
		_b_bevel(body, Vector3(0.24, 0.15, 0.24), Vector3(0.0, 1.80, -0.01), trim, 0.034)
		_b_bevel(body, Vector3(0.05, 0.20, 0.22), Vector3(0.0, 1.94, -0.06), accent, 0.014, Vector3(0.16, 0.0, 0.0))
		_b_bevel(body, Vector3(0.10, 0.08, 0.03), Vector3(0.0, 1.69, 0.135), Color(0.08, 0.08, 0.08), 0.010)
	else:
		_b_bevel(body, Vector3(0.24, 0.12, 0.24), Vector3(0.0, 1.81, -0.02), hair, 0.034)
		for i in 4:
			_b_cone(body, 0.040, 0.18, Vector3(-0.09 + 0.06 * float(i), 1.88, -0.04), hair, Vector3(-0.20, 0.0, 0.14 * float(i - 2)), 5)
	_b_box(body, Vector3(0.05, 0.10, 0.04), Vector3(0.055, 1.735, 0.135), accent, Vector3(0.0, 0.0, 0.25))
	_eyes(glow, s, glowc)
	# Раскалённая кромка юбки (emissive) для багрового скина.
	if detail == "burn":
		for side in [-1.0, 1.0]:
			_b_box(glow, Vector3(0.30, 0.025, 0.02), Vector3(0.13 * side, 0.66, 0.14), glowc, Vector3(0.0, 0.0, 0.10 * side))
	# Короткий плащ.
	_cloak_volume(cloak, 0.52, 0.68, cape, trim, 3, 0.065, 0.14)
	match String(s.get("weapon", "chain")):
		"spear_shield":
			_weapon_spear(wr, trim, cloth2)
			_weapon_round_shield(arm_low_l, cloth2, trim, accent)
		"twin_blade":
			_weapon_short_blade(wr, trim)
			_weapon_short_blade(wl, trim)
		_:
			_weapon_chain_blades(wr, trim, accent)


static func _build_klinok(
	body: Array, arm_up_l: Array, arm_up_r: Array, arm_low_l: Array, arm_low_r: Array,
	leg_up: Array, leg_low: Array, cloak: Array, wr: Array, wl: Array, wr_glow: Array, glow: Array, s: Dictionary
) -> void:
	var detail := String(s.get("detail", ""))
	var pal: Dictionary = s["pal"]
	var cloth := _pc(pal, "cloth")
	var cloth2 := _pc(pal, "cloth2")
	var trim := _pc(pal, "trim")
	var accent := _pc(pal, "accent")
	var hair := _pc(pal, "hair")
	var cape := _pc(pal, "cape")
	var glowc := _pc(pal, "glowc")
	# Оливковая куртка с белой вставкой.
	_b_bevel(body, Vector3(0.44, 0.36, 0.29), Vector3(0.0, 1.30, 0.0), cloth, 0.045)
	_b_bevel(body, Vector3(0.16, 0.32, 0.05), Vector3(0.0, 1.32, 0.16), accent, 0.014)
	for side in [-1.0, 1.0]:
		_b_box(body, Vector3(0.10, 0.18, 0.05), Vector3(0.15 * side, 1.33, 0.155), accent, Vector3(0.0, 0.0, 0.20 * side))
	_b_bevel(body, Vector3(0.34, 0.06, 0.29), Vector3(0.0, 1.05, 0.0), trim, 0.016)
	# Белый шарф/кушак.
	_b_bevel(body, Vector3(0.28, 0.10, 0.10), Vector3(0.0, 1.55, -0.02), accent, 0.020, Vector3(-0.10, 0.0, 0.0))
	_b_bevel(cloak, Vector3(0.11, 0.42, 0.07), Vector3(-0.06, -0.26, 0.02), accent, 0.018, Vector3(0.0, 0.0, 0.10))
	_b_bevel(cloak, Vector3(0.09, 0.30, 0.06), Vector3(0.07, -0.22, 0.03), accent.darkened(0.10), 0.016, Vector3(0.0, 0.0, -0.12))
	# Короткие тёмные волосы / капюшон.
	if detail == "hood":
		_b_cone(body, 0.19, 0.34, Vector3(0.0, 1.86, -0.09), cloth2, Vector3(0.18, 0.0, 0.0), 8)
		_b_bevel(body, Vector3(0.24, 0.055, 0.22), Vector3(0.0, 1.65, 0.01), cloth2.darkened(0.05), 0.016)
		_b_bevel(body, Vector3(0.21, 0.13, 0.05), Vector3(0.0, 1.69, 0.10), Color(0.05, 0.05, 0.07), 0.012)
	else:
		_b_bevel(body, Vector3(0.24, 0.13, 0.24), Vector3(0.0, 1.81, -0.02), hair, 0.034)
		for i in 3:
			_b_cone(body, 0.038, 0.14, Vector3(-0.07 + 0.07 * float(i), 1.88, -0.03), hair.lightened(0.06), Vector3(-0.30, 0.0, 0.20 * float(i - 1)), 5)
	_eyes(glow, s, accent)
	# ODM-коробки на бёдрах и тросы.
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.10, 0.13, 0.16), Vector3(0.20 * side, 0.94, -0.02), trim, 0.016)
		_b_cyl(body, 0.022, 0.022, 0.08, Vector3(0.20 * side, 0.99, 0.07), trim.lightened(0.18), Vector3(PI * 0.5, 0.0, 0.0), 5)
		_b_box(leg_up, Vector3(0.02, 0.30, 0.02), Vector3(0.055 * side, -0.16, 0.075), trim.lightened(0.15))
	# Плащ/накидка.
	if detail == "cloak":
		_cloak_volume(cloak, 0.56, 0.94, cape, accent, 4, 0.065, 0.14)
	match String(s.get("weapon", "pair")):
		"odm_pair":
			_weapon_odm_blade(wr, trim, cloth2, 0.78, 1)
			_weapon_odm_blade(wl, trim, cloth2, 0.78, 1)
		"long_blade":
			_weapon_odm_blade(wr, trim, cloth2, 1.02)
		_:
			_weapon_odm_blade(wr, trim, cloth2, 0.56)
			_weapon_odm_blade(wl, trim, cloth2, 0.56)


static func _weapon_blade(batch: Array, tint: float, blade_length: float) -> void:
	var grip := Color(0.24, 0.20, 0.18)
	var guard := Color(0.72, 0.62, 0.34)
	var steel := Color(0.72 * tint, 0.76 * tint, 0.82 * tint)
	var bl := maxf(blade_length, 0.26)
	_b_cyl(batch, 0.026, 0.030, 0.17, Vector3(0.0, -0.065, 0.0), grip, Vector3.ZERO, 7)
	_b_sphere(batch, 0.036, Vector3(0.0, 0.045, 0.0), guard.darkened(0.12), 5)
	_b_bevel(batch, Vector3(0.17, 0.035, 0.065), Vector3(0.0, -0.155, 0.0), guard, 0.012)
	_b_prism(batch, Vector2(0.062, 0.020), Vector2(0.040, 0.014), bl, Vector3(0.0, -0.175 - bl * 0.5, 0.008), steel, 0.34)
	_b_box(batch, Vector3(0.012, bl * 0.80, 0.024), Vector3(0.0, -0.175 - bl * 0.47, 0.018), steel.lightened(0.18))
	_b_cone(batch, 0.031, 0.075, Vector3(0.0, -0.185 - bl, 0.008), steel, Vector3(PI, 0.0, 0.0), 5)


static func _weapon_staff(wr: Array, wr_glow: Array) -> void:
	var wood := Color(0.40, 0.30, 0.22)
	_b_cyl(wr, 0.034, 0.044, 1.50, Vector3(0.0, 0.18, 0.02), wood, Vector3.ZERO, 7)
	_b_cyl(wr, 0.048, 0.048, 0.12, Vector3(0.0, 0.52, 0.02), GOLD, Vector3.ZERO, 6)
	_b_cyl(wr, 0.050, 0.050, 0.09, Vector3(0.0, -0.40, 0.02), GOLD, Vector3.ZERO, 6)
	# Раздвоенная вершина с шаром внутри.
	for side in [-1.0, 1.0]:
		_b_seg(wr, Vector3(0.0, 0.60, 0.02), Vector3(0.13 * side, 0.86, 0.02), 0.026, GOLD)
		_b_seg(wr, Vector3(0.13 * side, 0.86, 0.02), Vector3(0.10 * side, 1.04, 0.02), 0.020, GOLD)
	_b_sphere(wr_glow, 0.12, Vector3(0.0, 0.97, 0.02), Color(0.55, 1.0, 0.85), 10)
	_b_sphere(wr_glow, 0.065, Vector3(0.0, 0.97, 0.06), Color(0.85, 1.0, 0.95), 8)
	_b_ring(wr_glow, 0.19, Vector3(0.0, 0.97, 0.02), Color(0.42, 0.95, 0.78), Vector3(1.0, 0.8, 1.0), 0.018)


## Веб-плеть: сегменты паутины с крюком на конце.
static func _weapon_web_whip(wr: Array, web := Color(0.86, 0.93, 1.0), glowc := Color(0.55, 0.80, 1.0)) -> void:
	_b_cyl(wr, 0.030, 0.034, 0.10, Vector3(0.0, -0.03, 0.02), web.darkened(0.18), Vector3.ZERO, 6)
	_b_seg(wr, Vector3(0.0, -0.06, 0.02), Vector3(0.0, -0.30, 0.06), 0.024, web)
	_b_seg(wr, Vector3(0.0, -0.30, 0.06), Vector3(0.0, -0.54, 0.14), 0.020, web)
	_b_seg(wr, Vector3(0.0, -0.54, 0.14), Vector3(0.0, -0.72, 0.26), 0.016, web)
	_b_seg(wr, Vector3(0.0, -0.72, 0.26), Vector3(0.0, -0.80, 0.40), 0.013, web)
	for side in [-1.0, 1.0]:
		_b_box(wr, Vector3(0.02, 0.02, 0.13), Vector3(0.035 * side, -0.82, 0.44), web, Vector3(0.25, 0.0, 0.0))
	_b_sphere(wr, 0.030, Vector3(0.0, -0.80, 0.40), glowc, 5)


## Когти: накладка и три лезвия.
static func _weapon_claw(wr: Array, trim := GOLD, blade := Color(0.78, 0.12, 0.16)) -> void:
	_b_box(wr, Vector3(0.10, 0.10, 0.12), Vector3(0.0, -0.02, 0.03), blade.darkened(0.35))
	_b_box(wr, Vector3(0.11, 0.035, 0.12), Vector3(0.0, 0.02, 0.03), trim)
	for i in 3:
		var x := -0.035 + 0.035 * float(i)
		_b_box(wr, Vector3(0.018, 0.020, 0.34), Vector3(x, -0.02, 0.19), blade)
		_b_cone(wr, 0.014, 0.10, Vector3(x, -0.02, 0.40), blade.lightened(0.25), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_b_sphere(wr, 0.016, Vector3(0.0, 0.02, 0.09), trim, 5)


## Двуручный меч: длинный клинок, широкое перекрестье, навершие.
static func _weapon_greatsword(batch: Array, metal: Color, trim: Color, length := 1.30) -> void:
	_b_cyl(batch, 0.032, 0.040, 0.28, Vector3(0.0, -0.10, 0.0), Color(0.24, 0.20, 0.17), Vector3.ZERO, 6)
	_b_sphere(batch, 0.045, Vector3(0.0, 0.05, 0.0), trim, 6)
	_b_box(batch, Vector3(0.32, 0.05, 0.08), Vector3(0.0, -0.24, 0.0), trim)
	_b_box(batch, Vector3(0.095, length, 0.032), Vector3(0.0, -0.27 - length * 0.5, 0.012), metal)
	_b_box(batch, Vector3(0.030, length * 0.88, 0.040), Vector3(0.0, -0.27 - length * 0.5, 0.012), metal.lightened(0.18))
	_b_cone(batch, 0.050, 0.15, Vector3(0.0, -0.27 - length - 0.05, 0.012), metal, Vector3(PI, 0.0, 0.0), 5)


## Тяжёлый молот: короткая рукоять, массивный боёк и боковые шипы.
static func _weapon_maul(batch: Array, metal: Color, accent: Color) -> void:
	_b_cyl(batch, 0.045, 0.055, 1.00, Vector3(0.0, -0.14, 0.0), Color(0.26, 0.21, 0.18), Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.38, 0.28, 0.30), Vector3(0.0, -0.70, 0.0), metal)
	_b_box(batch, Vector3(0.40, 0.07, 0.32), Vector3(0.0, -0.70, 0.0), accent)
	for side in [-1.0, 1.0]:
		_b_cone(batch, 0.06, 0.16, Vector3(0.21 * side, -0.70, 0.0), metal.lightened(0.20), Vector3(0.0, 0.0, -PI * 0.5 * side), 5)
	_b_box(batch, Vector3(0.10, 0.12, 0.10), Vector3(0.0, -0.88, 0.0), Color(0.34, 0.30, 0.26))


## Длинная катана: тонкий клинок, малая гарда, навершие.
static func _weapon_katana(batch: Array, trim: Color, length := 0.86) -> void:
	_b_cyl(batch, 0.026, 0.030, 0.24, Vector3(0.0, -0.04, 0.0), Color(0.20, 0.16, 0.14), Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.015, 0.24, 0.02), Vector3(0.0, -0.04, 0.028), trim)
	_b_cyl(batch, 0.075, 0.075, 0.022, Vector3(0.0, -0.16, 0.0), trim, Vector3.ZERO, 8)
	_b_box(batch, Vector3(0.042, length, 0.018), Vector3(0.0, -0.18 - length * 0.5, 0.010), Color(0.84, 0.86, 0.90))
	_b_box(batch, Vector3(0.014, length * 0.94, 0.024), Vector3(0.004, -0.18 - length * 0.5, 0.010), Color(0.96, 0.97, 1.0))
	_b_cone(batch, 0.028, 0.09, Vector3(0.0, -0.18 - length - 0.03, 0.010), Color(0.90, 0.92, 0.96), Vector3(PI, 0.0, 0.0), 5)


## Короткий клинок для парного боя.
static func _weapon_short_blade(batch: Array, trim: Color) -> void:
	_b_cyl(batch, 0.024, 0.028, 0.15, Vector3(0.0, -0.06, 0.0), Color(0.22, 0.18, 0.16), Vector3.ZERO, 6)
	_b_sphere(batch, 0.030, Vector3(0.0, 0.035, 0.0), trim.darkened(0.15), 5)
	_b_bevel(batch, Vector3(0.13, 0.030, 0.05), Vector3(0.0, -0.14, 0.0), trim, 0.010)
	_b_prism(batch, Vector2(0.050, 0.016), Vector2(0.036, 0.012), 0.34, Vector3(0.0, -0.32, 0.008), Color(0.80, 0.84, 0.90), 0.34)
	_b_box(batch, Vector3(0.010, 0.26, 0.020), Vector3(0.0, -0.31, 0.016), Color(0.92, 0.94, 0.98))
	_b_cone(batch, 0.026, 0.08, Vector3(0.0, -0.51, 0.008), Color(0.88, 0.92, 0.98), Vector3(PI, 0.0, 0.0), 5)


## Снайперская винтовка: длинный ствол, прицел, ложе.
static func _weapon_long_rifle(batch: Array, metal: Color, accent: Color) -> void:
	_b_bevel(batch, Vector3(0.060, 0.085, 0.68), Vector3(0.0, -0.01, 0.12), metal, 0.016)
	_b_bevel(batch, Vector3(0.050, 0.14, 0.17), Vector3(0.0, -0.095, -0.19), metal.darkened(0.18), 0.014)
	_b_bevel(batch, Vector3(0.052, 0.055, 0.20), Vector3(0.0, 0.035, 0.02), metal.lightened(0.06), 0.010)
	_b_cyl(batch, 0.017, 0.017, 0.60, Vector3(0.0, 0.01, 0.73), metal.darkened(0.30), Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_cyl(batch, 0.024, 0.024, 0.07, Vector3(0.0, 0.01, 1.05), metal.darkened(0.20), Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_cyl(batch, 0.032, 0.032, 0.18, Vector3(0.0, 0.10, 0.24), metal.darkened(0.12), Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_cyl(batch, 0.036, 0.036, 0.02, Vector3(0.0, 0.10, 0.34), accent, Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_box(batch, Vector3(0.026, 0.026, 0.26), Vector3(0.0, 0.045, 0.06), accent)
	_b_bevel(batch, Vector3(0.040, 0.11, 0.06), Vector3(0.0, -0.10, 0.02), Color(0.16, 0.16, 0.18), 0.010)


static func _weapon_pistol(batch: Array, metal: Color, accent: Color) -> void:
	_b_bevel(batch, Vector3(0.050, 0.10, 0.21), Vector3(0.0, -0.01, 0.08), metal, 0.014)
	_b_cyl(batch, 0.015, 0.015, 0.09, Vector3(0.0, 0.012, 0.215), metal.darkened(0.24), Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_bevel(batch, Vector3(0.042, 0.12, 0.055), Vector3(0.0, -0.10, -0.005), metal.darkened(0.22), 0.010)
	_b_box(batch, Vector3(0.012, 0.016, 0.055), Vector3(0.0, 0.055, 0.075), accent)
	_b_box(batch, Vector3(0.028, 0.022, 0.026), Vector3(0.0, 0.052, 0.15), accent)


## Посох-лампада: чаша со светом и подвес.
static func _weapon_lamp_staff(wr: Array, wr_glow: Array, trim: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.034, 0.044, 1.42, Vector3(0.0, 0.16, 0.02), Color(0.34, 0.26, 0.20), Vector3.ZERO, 7)
	_b_cyl(wr, 0.070, 0.050, 0.10, Vector3(0.0, 0.86, 0.02), trim, Vector3.ZERO, 8)
	_b_box(wr, Vector3(0.10, 0.03, 0.03), Vector3(0.0, 0.94, 0.02), trim)
	_b_seg(wr, Vector3(0.10, 0.94, 0.02), Vector3(0.16, 0.80, 0.02), 0.012, trim)
	_b_sphere(wr_glow, 0.10, Vector3(0.16, 0.70, 0.02), glowc, 9)
	_b_ring(wr_glow, 0.14, Vector3(0.16, 0.70, 0.02), glowc.lightened(0.25), Vector3(1.0, 0.6, 1.0), 0.016)
	_b_cyl(wr, 0.050, 0.050, 0.09, Vector3(0.0, -0.36, 0.02), trim, Vector3.ZERO, 6)


## Посох света: высокий посох с сияющим навершием.
static func _weapon_light_staff(wr: Array, wr_glow: Array, trim: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.034, 0.044, 1.48, Vector3(0.0, 0.18, 0.02), Color(0.34, 0.30, 0.26), Vector3.ZERO, 7)
	_b_cyl(wr, 0.085, 0.085, 0.025, Vector3(0.0, 0.90, 0.02), trim, Vector3.ZERO, 8)
	_b_sphere(wr_glow, 0.11, Vector3(0.0, 0.98, 0.02), glowc, 10)
	_b_ring(wr_glow, 0.17, Vector3(0.0, 0.98, 0.02), glowc.lightened(0.25), Vector3(1.0, 0.75, 1.0), 0.018)
	_b_cyl(wr, 0.050, 0.050, 0.09, Vector3(0.0, -0.36, 0.02), trim, Vector3.ZERO, 6)


## Коса: древко, перекладина и широкое изогнутое лезвие.
static func _weapon_scythe(wr: Array, metal: Color, trim: Color, accent: Color) -> void:
	_b_cyl(wr, 0.038, 0.046, 1.30, Vector3(0.0, 0.20, 0.02), Color(0.24, 0.18, 0.16), Vector3.ZERO, 7)
	_b_box(wr, Vector3(0.30, 0.045, 0.045), Vector3(0.12, 0.82, 0.02), trim)
	_b_box(wr, Vector3(0.10, 0.035, 0.035), Vector3(0.26, 0.80, 0.02), trim)
	_b_box(wr, Vector3(0.30, 0.055, 0.02), Vector3(0.36, 0.72, 0.02), metal, Vector3(0.0, 0.0, -0.55))
	_b_box(wr, Vector3(0.24, 0.050, 0.02), Vector3(0.55, 0.56, 0.02), metal, Vector3(0.0, 0.0, -0.95))
	_b_cone(wr, 0.040, 0.14, Vector3(0.67, 0.42, 0.02), accent, Vector3(0.0, 0.0, -2.1), 5)
	_b_cyl(wr, 0.048, 0.048, 0.09, Vector3(0.0, -0.34, 0.02), trim, Vector3.ZERO, 6)


## Кузнечный молот: боёк с раскалённой полосой (emissive).
static func _weapon_forge_hammer(wr: Array, wr_glow: Array, metal: Color, trim: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.048, 0.056, 0.96, Vector3(0.0, -0.12, 0.0), Color(0.24, 0.19, 0.16), Vector3.ZERO, 6)
	_b_box(wr, Vector3(0.34, 0.24, 0.28), Vector3(0.0, -0.68, 0.0), metal)
	_b_box(wr, Vector3(0.36, 0.06, 0.30), Vector3(0.0, -0.68, 0.0), trim)
	_b_box(wr_glow, Vector3(0.30, 0.035, 0.24), Vector3(0.0, -0.70, 0.0), glowc)
	_b_box(wr, Vector3(0.10, 0.12, 0.10), Vector3(0.0, -0.86, 0.0), trim.darkened(0.20))


## Когти: накладка и три лезвия.
static func _weapon_claws(batch: Array, blade: Color, trim: Color) -> void:
	_b_box(batch, Vector3(0.10, 0.10, 0.12), Vector3(0.0, -0.02, 0.03), trim.darkened(0.35))
	_b_box(batch, Vector3(0.11, 0.035, 0.12), Vector3(0.0, 0.02, 0.03), trim)
	for i in 3:
		var x := -0.035 + 0.035 * float(i)
		_b_box(batch, Vector3(0.018, 0.020, 0.32), Vector3(x, -0.02, 0.18), blade)
		_b_cone(batch, 0.014, 0.10, Vector3(x, -0.02, 0.38), blade.lightened(0.25), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_b_sphere(batch, 0.016, Vector3(0.0, 0.02, 0.09), trim, 5)


## Тесак: широкое короткое лезвие с крюком на обухе.
static func _weapon_cleaver(batch: Array, metal: Color, grip: Color) -> void:
	_b_cyl(batch, 0.030, 0.035, 0.22, Vector3(0.0, -0.08, 0.0), Color(0.22, 0.17, 0.14), Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.055, 0.42, 0.05), Vector3(0.02, -0.38, 0.012), metal)
	_b_box(batch, Vector3(0.030, 0.36, 0.056), Vector3(-0.030, -0.38, 0.012), grip)
	_b_box(batch, Vector3(0.16, 0.10, 0.05), Vector3(0.10, -0.26, 0.012), metal.lightened(0.12), Vector3(0.0, 0.0, 0.35))
	_b_cone(batch, 0.030, 0.12, Vector3(0.18, -0.22, 0.012), metal, Vector3(0.0, 0.0, -0.9), 5)
	_b_box(batch, Vector3(0.14, 0.035, 0.06), Vector3(0.0, -0.17, 0.0), grip)


## Паутинные клинки: белое лезвие и плетёная гарда.
static func _weapon_web_blade(batch: Array, web: Color, glowc: Color) -> void:
	_b_cyl(batch, 0.026, 0.030, 0.16, Vector3(0.0, -0.06, 0.0), Color(0.20, 0.22, 0.28), Vector3.ZERO, 6)
	for i in 2:
		_b_ring(batch, 0.060 - 0.012 * float(i), Vector3(0.0, -0.14, 0.0), web, Vector3(1.0, 0.5, 1.0), 0.008)
	_b_box(batch, Vector3(0.030, 0.46, 0.018), Vector3(0.0, -0.42, 0.010), web)
	_b_box(batch, Vector3(0.012, 0.40, 0.022), Vector3(0.0, -0.42, 0.012), glowc)
	_b_cone(batch, 0.020, 0.10, Vector3(0.0, -0.68, 0.010), web, Vector3(PI, 0.0, 0.0), 5)


## Клинок «стенда»: рукоять в руке, полупрозрачное лезвие в glow-меше.
static func _weapon_stand_blade(wr: Array, wr_glow: Array, grip: Color, trim: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.030, 0.034, 0.20, Vector3(0.0, -0.06, 0.0), grip, Vector3.ZERO, 6)
	_b_box(wr, Vector3(0.18, 0.04, 0.05), Vector3(0.0, -0.16, 0.0), trim)
	_b_box(wr_glow, Vector3(0.075, 0.86, 0.020), Vector3(0.0, -0.62, 0.012), glowc)
	_b_sphere(wr_glow, 0.09, Vector3(0.0, -0.16, 0.0), Color(glowc.r, glowc.g, glowc.b, 0.40), 7)


## Кулак-накладка «стенда». spiked — усиленный вариант с шипами и свечением.
static func _weapon_stand_fist(wr: Array, wr_glow: Array, color: Color, trim: Color, scale := 1.0, spiked := false) -> void:
	_b_box(wr, Vector3(0.19 * scale, 0.17 * scale, 0.20 * scale), Vector3(0.0, -0.02, 0.04), color)
	_b_box(wr, Vector3(0.20 * scale, 0.05, 0.21 * scale), Vector3(0.0, 0.05, 0.04), trim)
	for i in 3:
		_b_box(wr, Vector3(0.045, 0.06, 0.05), Vector3(-0.055 + 0.055 * float(i), -0.09, 0.10), color.lightened(0.12))
	if spiked:
		for i in 3:
			_b_cone(wr, 0.026, 0.14, Vector3(-0.06 + 0.06 * float(i), -0.12, 0.14), trim, Vector3(PI * 0.5, 0.0, 0.0), 5)
		_b_sphere(wr_glow, 0.13, Vector3(0.0, -0.02, 0.09), Color(color.r, color.g, color.b, 0.40), 8)


## Длинный кинжал.
static func _weapon_long_dagger(batch: Array, trim: Color, grip: Color) -> void:
	_b_cyl(batch, 0.026, 0.030, 0.18, Vector3(0.0, -0.06, 0.0), grip, Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.15, 0.032, 0.055), Vector3(0.0, -0.15, 0.0), trim)
	_b_box(batch, Vector3(0.050, 0.66, 0.016), Vector3(0.0, -0.48, 0.010), Color(0.84, 0.86, 0.90))
	_b_cone(batch, 0.028, 0.10, Vector3(0.0, -0.86, 0.010), Color(0.92, 0.94, 0.98), Vector3(PI, 0.0, 0.0), 5)


## Арбалет: ложе, плечи, тетива и болт.
static func _weapon_crossbow(batch: Array, body_col: Color, metal: Color, accent: Color) -> void:
	_b_box(batch, Vector3(0.07, 0.07, 0.50), Vector3(0.0, 0.0, 0.16), body_col)
	_b_box(batch, Vector3(0.05, 0.10, 0.08), Vector3(0.0, -0.08, -0.04), metal)
	_b_box(batch, Vector3(0.34, 0.035, 0.06), Vector3(0.0, 0.06, 0.34), metal, Vector3(0.0, 0.35, 0.0))
	_b_box(batch, Vector3(0.34, 0.035, 0.06), Vector3(0.0, 0.06, 0.34), metal, Vector3(0.0, -0.35, 0.0))
	_b_box(batch, Vector3(0.56, 0.012, 0.012), Vector3(0.0, 0.06, 0.20), accent)
	_b_cyl(batch, 0.014, 0.014, 0.34, Vector3(0.0, 0.06, 0.34), metal.lightened(0.30), Vector3(PI * 0.5, 0.0, 0.0), 5)


## Кунай: кольцо на навершии и короткое лезвие.
static func _weapon_kunai(batch: Array, metal: Color, accent: Color) -> void:
	_b_ring(batch, 0.045, Vector3(0.0, 0.05, 0.0), metal, Vector3(1.0, 0.6, 1.0), 0.008)
	_b_cyl(batch, 0.018, 0.022, 0.16, Vector3(0.0, -0.06, 0.0), accent, Vector3.ZERO, 5)
	_b_box(batch, Vector3(0.045, 0.26, 0.014), Vector3(0.0, -0.26, 0.01), metal)
	_b_cone(batch, 0.026, 0.10, Vector3(0.0, -0.43, 0.01), metal.lightened(0.20), Vector3(PI, 0.0, 0.0), 5)


## Лунный клинок: рукоять и энергетическое лезвие.
static func _weapon_moon_blade(wr: Array, wr_glow: Array, metal: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.026, 0.030, 0.18, Vector3(0.0, -0.06, 0.0), metal, Vector3.ZERO, 6)
	_b_ring(wr, 0.06, Vector3(0.0, -0.14, 0.0), metal.lightened(0.20), Vector3(1.0, 0.5, 1.0), 0.010)
	_b_box(wr_glow, Vector3(0.050, 0.46, 0.018), Vector3(0.0, -0.40, 0.012), glowc)
	_b_cone(wr_glow, 0.030, 0.12, Vector3(0.0, -0.68, 0.012), glowc.lightened(0.30), Vector3(PI, 0.0, 0.0), 5)


## Гарпун: древко, зубчатый наконечник и цепь на навершии.
static func _weapon_harpoon(batch: Array, metal: Color, grip: Color, accent: Color, length := 0.86) -> void:
	_b_cyl(batch, 0.028, 0.034, length, Vector3(0.0, -length * 0.35, 0.0), grip, Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.11, 0.035, 0.05), Vector3(0.0, -length * 0.72, 0.0), accent)
	_b_cone(batch, 0.055, 0.20, Vector3(0.0, -length * 0.72 - 0.14, 0.0), metal, Vector3(PI, 0.0, 0.0), 5)
	for side in [-1.0, 1.0]:
		_b_box(batch, Vector3(0.020, 0.10, 0.020), Vector3(0.045 * side, -length * 0.72 - 0.10, 0.0), metal, Vector3(0.0, 0.0, 0.55 * side))
	for i in 3:
		_b_ring(batch, 0.032, Vector3(0.0, 0.06 + 0.055 * float(i), 0.0), metal.darkened(0.10), Vector3(1.0, 0.6, 1.0), 0.007)


## Цепь с крюком: рукоять, звенья и крюк.
static func _weapon_chain_hook(batch: Array, metal: Color, grip: Color, glowc: Color) -> void:
	_b_cyl(batch, 0.032, 0.038, 0.20, Vector3(0.0, -0.06, 0.0), grip, Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.12, 0.035, 0.05), Vector3(0.0, -0.16, 0.0), glowc)
	var prev := Vector3(0.0, -0.18, 0.02)
	for i in 4:
		var nxt := Vector3(0.02 * float(i - 2), -0.28 - 0.12 * float(i), 0.05 + 0.02 * float(i))
		_b_seg(batch, prev, nxt, 0.026, metal)
		_b_ring(batch, 0.030, nxt, metal.lightened(0.12), Vector3(1.0, 0.5, 1.0), 0.007)
		prev = nxt
	_b_box(batch, Vector3(0.045, 0.24, 0.045), Vector3(prev.x, prev.y - 0.12, prev.z), metal.lightened(0.20))
	_b_box(batch, Vector3(0.040, 0.06, 0.16), Vector3(prev.x, prev.y - 0.22, prev.z + 0.06), metal.lightened(0.20))
	_b_cone(batch, 0.026, 0.12, Vector3(prev.x, prev.y - 0.26, prev.z + 0.14), glowc, Vector3(-PI * 0.5, 0.0, 0.0), 5)


## Кадило: цепь, чаша и светящиеся угли.
static func _weapon_censer(wr: Array, wr_glow: Array, trim: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.030, 0.036, 0.34, Vector3(0.0, 0.06, 0.02), Color(0.30, 0.26, 0.22), Vector3.ZERO, 6)
	_b_box(wr, Vector3(0.18, 0.03, 0.03), Vector3(0.09, 0.24, 0.02), trim)
	_b_seg(wr, Vector3(0.17, 0.24, 0.02), Vector3(0.17, 0.02, 0.02), 0.014, trim)
	_b_cyl(wr, 0.085, 0.055, 0.11, Vector3(0.17, -0.06, 0.02), trim, Vector3.ZERO, 8)
	_b_sphere(wr_glow, 0.075, Vector3(0.17, -0.02, 0.02), glowc, 8)
	_b_ring(wr_glow, 0.11, Vector3(0.17, -0.02, 0.02), glowc.lightened(0.25), Vector3(1.0, 0.55, 1.0), 0.014)
	_b_cyl(wr, 0.045, 0.045, 0.08, Vector3(0.0, -0.14, 0.02), trim, Vector3.ZERO, 6)


## Двуручный топор с двумя лезвиями (в отличие от базового одноручного).
static func _weapon_double_axe(batch: Array, metal: Color, trim: Color, grip: Color) -> void:
	_b_cyl(batch, 0.045, 0.052, 1.04, Vector3(0.0, -0.10, 0.0), grip, Vector3.ZERO, 7)
	for side in [-1.0, 1.0]:
		_b_box(batch, Vector3(0.30, 0.38, 0.06), Vector3(0.27 * side, -0.64, 0.0), metal)
		_b_box(batch, Vector3(0.33, 0.40, 0.025), Vector3(0.28 * side, -0.64, 0.040), trim)
		_b_cone(batch, 0.07, 0.20, Vector3(0.44 * side, -0.64, 0.0), metal.lightened(0.15), Vector3(0.0, 0.0, -PI * 0.5 * side), 5)
	_b_box(batch, Vector3(0.18, 0.10, 0.12), Vector3(0.0, -0.44, 0.0), trim)
	_b_sphere(batch, 0.055, Vector3(0.0, 0.10, 0.0), trim, 6)
	_b_cone(batch, 0.075, 0.20, Vector3(0.0, -0.88, 0.0), grip.lightened(0.20), Vector3(PI, 0.0, 0.0), 6)


## Паутинный цеп: рукоять, цепь и шипастый шар на конце.
static func _weapon_web_flail(batch: Array, web: Color, glowc: Color) -> void:
	_b_cyl(batch, 0.030, 0.034, 0.16, Vector3(0.0, -0.05, 0.02), web.darkened(0.22), Vector3.ZERO, 6)
	_b_ring(batch, 0.055, Vector3(0.0, -0.13, 0.02), web, Vector3(1.0, 0.6, 1.0), 0.008)
	var prev := Vector3(0.0, -0.16, 0.02)
	for i in 4:
		var nxt := Vector3(0.05 * float(i % 2), -0.28 - 0.11 * float(i), 0.04 + 0.05 * float(i))
		_b_seg(batch, prev, nxt, 0.022, web)
		prev = nxt
	_b_sphere(batch, 0.11, prev, web.darkened(0.10), 8)
	for i in 6:
		var a := TAU * float(i) / 6.0
		_b_cone(batch, 0.026, 0.13, prev + Vector3(cos(a) * 0.12, sin(a) * 0.12, 0.0), glowc.lightened(0.20), Vector3(0.0, 0.0, a - PI * 0.5), 5)


## Золотая когтевая рукавица: четыре длинных лезвия и самоцвет.
static func _weapon_gold_claw(batch: Array, trim: Color, blade: Color) -> void:
	_b_box(batch, Vector3(0.12, 0.12, 0.14), Vector3(0.0, -0.02, 0.03), trim.darkened(0.25))
	_b_box(batch, Vector3(0.13, 0.04, 0.14), Vector3(0.0, 0.03, 0.03), trim)
	for i in 4:
		var x := -0.051 + 0.034 * float(i)
		_b_box(batch, Vector3(0.015, 0.022, 0.40 - 0.02 * float(abs(i - 1))), Vector3(x, -0.02, 0.22), blade)
		_b_cone(batch, 0.012, 0.11, Vector3(x, -0.02, 0.48 - 0.02 * float(abs(i - 1))), blade.lightened(0.30), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_b_sphere(batch, 0.022, Vector3(0.0, 0.03, 0.09), trim.lightened(0.30), 6)


## Трезубец-гарпун: три зубца и цепь на древке.
static func _weapon_trident(batch: Array, metal: Color, grip: Color, accent: Color) -> void:
	_b_cyl(batch, 0.030, 0.036, 0.92, Vector3(0.0, -0.28, 0.0), grip, Vector3.ZERO, 6)
	_b_box(batch, Vector3(0.26, 0.04, 0.05), Vector3(0.0, -0.72, 0.0), accent)
	for side in [-1.0, 1.0]:
		_b_cone(batch, 0.040, 0.26, Vector3(0.10 * side, -0.84, 0.0), metal, Vector3(PI, 0.0, 0.0), 5)
	_b_cone(batch, 0.050, 0.34, Vector3(0.0, -0.90, 0.0), metal.lightened(0.10), Vector3(PI, 0.0, 0.0), 5)
	for i in 3:
		_b_ring(batch, 0.032, Vector3(0.0, 0.02 + 0.055 * float(i), 0.0), metal.darkened(0.10), Vector3(1.0, 0.6, 1.0), 0.007)


## Копьё света: древко и сияющее острие.
static func _weapon_light_spear(wr: Array, wr_glow: Array, trim: Color, glowc: Color) -> void:
	_b_cyl(wr, 0.030, 0.038, 1.22, Vector3(0.0, 0.10, 0.02), Color(0.32, 0.30, 0.28), Vector3.ZERO, 6)
	_b_cyl(wr, 0.055, 0.055, 0.05, Vector3(0.0, 0.70, 0.02), trim, Vector3.ZERO, 8)
	_b_box(wr_glow, Vector3(0.070, 0.34, 0.030), Vector3(0.0, 0.90, 0.02), glowc)
	_b_cone(wr_glow, 0.055, 0.20, Vector3(0.0, 1.16, 0.02), glowc.lightened(0.30), Vector3.ZERO, 5)


## Простое копьё.
static func _weapon_spear(batch: Array, metal: Color, grip: Color) -> void:
	_b_cyl(batch, 0.028, 0.034, 1.28, Vector3(0.0, 0.12, 0.02), grip, Vector3.ZERO, 6)
	_b_cyl(batch, 0.050, 0.050, 0.05, Vector3(0.0, 0.74, 0.02), metal, Vector3.ZERO, 8)
	_b_cone(batch, 0.070, 0.32, Vector3(0.0, 0.92, 0.02), metal, Vector3.ZERO, 6)
	_b_cone(batch, 0.040, 0.10, Vector3(0.0, -0.50, 0.02), metal.darkened(0.20), Vector3(PI, 0.0, 0.0), 5)


## Круглый щит на левом предплечье.
static func _weapon_round_shield(batch: Array, cloth: Color, trim: Color, accent: Color) -> void:
	_b_cyl(batch, 0.30, 0.30, 0.055, Vector3(-0.12, -0.16, 0.085), cloth, Vector3(PI * 0.5, 0.0, 0.0), 12)
	_b_cyl(batch, 0.315, 0.315, 0.020, Vector3(-0.12, -0.16, 0.062), trim, Vector3(PI * 0.5, 0.0, 0.0), 12)
	_b_sphere(batch, 0.075, Vector3(-0.12, -0.16, 0.12), accent, 8)
	_b_box(batch, Vector3(0.05, 0.36, 0.02), Vector3(-0.12, -0.16, 0.12), trim, Vector3(0.0, 0.0, 0.6))


## ODM-клинок: длинное тонкое лезвие с гардой. guard 1 — усиленная гарда разведчика.
static func _weapon_odm_blade(batch: Array, metal: Color, grip: Color, length := 0.60, guard := 0) -> void:
	_b_cyl(batch, 0.022, 0.026, 0.16, Vector3(0.0, -0.06, 0.0), grip, Vector3.ZERO, 5)
	_b_box(batch, Vector3(0.12, 0.025, 0.05), Vector3(0.0, -0.14, 0.0), metal)
	if guard > 0:
		_b_box(batch, Vector3(0.20, 0.030, 0.05), Vector3(0.0, -0.14, 0.0), metal.darkened(0.20))
		for side in [-1.0, 1.0]:
			_b_box(batch, Vector3(0.02, 0.10, 0.03), Vector3(0.055 * side, -0.19, 0.02), Color(0.32, 0.46, 0.28), Vector3(0.0, 0.0, 0.30 * side))
	_b_box(batch, Vector3(0.036, length, 0.014), Vector3(0.0, -0.17 - length * 0.5, 0.008), Color(0.84, 0.87, 0.92))
	_b_cone(batch, 0.022, 0.09, Vector3(0.0, -0.17 - length - 0.02, 0.008), Color(0.92, 0.94, 0.98), Vector3(PI, 0.0, 0.0), 5)


## Цепные клинки: два коротких лезвия на цепи.
static func _weapon_chain_blades(batch: Array, metal: Color, accent: Color) -> void:
	_b_cyl(batch, 0.030, 0.034, 0.18, Vector3(0.0, -0.06, 0.0), Color(0.20, 0.18, 0.16), Vector3.ZERO, 6)
	var prev := Vector3(0.0, -0.16, 0.02)
	for i in 3:
		var nxt := Vector3(0.03 * float(i - 1), -0.26 - 0.10 * float(i), 0.05 + 0.05 * float(i))
		_b_seg(batch, prev, nxt, 0.024, metal.darkened(0.15))
		prev = nxt
	for side in [-1.0, 1.0]:
		_b_box(batch, Vector3(0.045, 0.28, 0.016), Vector3(prev.x + 0.06 * side, prev.y - 0.16, prev.z), metal)
		_b_cone(batch, 0.022, 0.09, Vector3(prev.x + 0.06 * side, prev.y - 0.32, prev.z), accent, Vector3(PI, 0.0, 0.0), 5)


## Скрытый клинок: наруч-футляр и выдвинутое лезвие вперёд.
static func _weapon_hidden_blade(wr: Array, case_col := Color(0.32, 0.24, 0.17), accent := Color(0.72, 0.16, 0.16)) -> void:
	_b_box(wr, Vector3(0.07, 0.08, 0.15), Vector3(0.0, -0.02, -0.02), case_col)
	_b_box(wr, Vector3(0.075, 0.025, 0.10), Vector3(0.0, 0.02, 0.0), accent)
	_b_box(wr, Vector3(0.026, 0.020, 0.34), Vector3(0.0, -0.03, 0.21), Color(0.78, 0.82, 0.88))
	_b_cone(wr, 0.020, 0.10, Vector3(0.0, -0.03, 0.42), Color(0.86, 0.90, 0.94), Vector3(PI * 0.5, 0.0, 0.0), 5)
	_b_box(wr, Vector3(0.03, 0.02, 0.05), Vector3(0.0, -0.03, 0.06), GOLD)


# ---------------------------------------------------------------- крипы
#
# Три читаемых тира: ополченец (меч + круглый щит), ветеран (копьё, гребень
# и шипы наплечников), элита (рогатый шлем, плащ, двуручник).
# Всё статичное — ноги, левая рука со щитом, корпус — мержится в Body.
# Отдельными узлами остаются только машущая правая рука и оружие
# (абсолютные цвета металла): 3 draw call на крипа, даже когда их десятки.

const MINION_HIP := 0.42


static func build_minion(visual_root: Node3D, base_color: Color, tier: float) -> Node3D:
	if visual_root == null:
		return null
	var key := "minion"
	if tier >= 3.5:
		key = "minion_elite"
	elif tier >= 2.0:
		key = "minion_vet"
	var m := _minion_meshes(key)
	var hip := float(m["hip"])
	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	var pivot := _pivot(root, "BodyPivot", Vector3(0.0, hip, 0.0))
	var mat := tint_material(base_color, true)
	_mesh_node(pivot, "Body", m["body"], Vector3(0.0, -hip, 0.0), mat)
	# Правая рука с оружием: Unit._animate_limbs качает её при ходьбе и ударе.
	var arm_r := _pivot(pivot, "ArmR", Vector3(float(m["shoulder_x"]), float(m["shoulder_y"]) - hip, 0.0))
	arm_r.rotation = m["arm_rot"]
	_mesh_node(arm_r, "ArmRMesh", m["arm_r"], Vector3.ZERO, mat)
	var wr := _pivot(arm_r, "WeaponR", Vector3(0.0, -0.40, 0.02))
	wr.rotation = m["weapon_rot"]
	_mesh_node(wr, "WeaponRMesh", m["weapon"], Vector3.ZERO, _abs_material(), false)
	return root


## Меши одного тира: body (статика), arm_r (пивот в плече), weapon (абсолютные
## цвета). Кэшируются по ключу: один ArrayMesh на весь тир.
static func _minion_meshes(key: String) -> Dictionary:
	if _creep_cache.has(key):
		return _creep_cache[key]
	var vet := key != "minion"
	var elite := key == "minion_elite"
	var bulk := 1.18 if elite else (1.05 if vet else 1.0)
	var lift := 0.055 if elite else (0.02 if vet else 0.0)
	var body := _batch()
	var arm_r := _batch()
	var weapon := _batch()
	var hip := MINION_HIP
	var shoulder_x := 0.19 * bulk
	var shoulder_y := 0.72 + lift
	var hip_x := 0.085 * bulk

	# --- ноги: сужающаяся призма, тёмная коленная накладка, гранёный сапог.
	for side in [-1.0, 1.0]:
		var x: float = hip_x * float(side)
		_b_prism(body, Vector2(0.120, 0.128) * bulk, Vector2(0.078, 0.090) * bulk,
			hip - 0.055, Vector3(x, (hip - 0.055) * 0.5, 0.0), _shade(0.40), 0.30)
		_b_bevel(body, Vector3(0.130, 0.080, 0.165) * bulk,
			Vector3(x, 0.040, 0.038), _shade(0.34), 0.024)

	# --- таз, пояс с пряжкой, торс, нагрудный табард, юбка.
	_b_box(body, Vector3(0.285, 0.175, 0.225) * bulk,
		Vector3(0.0, 0.405 + lift, 0.0), _shade(0.32))
	_b_box(body, Vector3(0.315, 0.056, 0.238) * bulk,
		Vector3(0.0, 0.505 + lift, 0.0), _shade(0.18))
	_b_bevel(body, Vector3(0.325, 0.245, 0.240) * bulk,
		Vector3(0.0, 0.645 + lift, 0.0), _shade(0.58), 0.045)
	if not elite:
		# Яркий табард и юбка — главный цвет команды у младших тиров.
		_b_bevel(body, Vector3(0.262, 0.175, 0.048) * bulk,
			Vector3(0.0, 0.640 + lift, 0.128 * bulk), _shade(0.97), 0.020)
		_b_box(body, Vector3(0.285, 0.165, 0.050) * bulk,
			Vector3(0.0, 0.375 + lift, 0.118 * bulk), _shade(0.62))
	_b_box(body, Vector3(0.075, 0.060, 0.032),
		Vector3(0.0, 0.505 + lift, 0.145 * bulk), _shade(0.92))

	# --- наплечники: фаска ловит свет и даёт широкий силуэт. Ветеран — с шипом.
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.185, 0.110, 0.205) * bulk,
			Vector3(0.19 * bulk * float(side), shoulder_y + 0.012, 0.0), _shade(0.84), 0.030)
		if vet:
			_b_cone(body, 0.042, 0.150,
				Vector3(0.245 * bulk * float(side), shoulder_y + 0.088, 0.0),
				_shade(0.94), Vector3(0.0, 0.0, -0.55 * float(side)), 5)
	_b_box(body, Vector3(0.150, 0.055, 0.140) * bulk,
		Vector3(0.0, shoulder_y + 0.055, -0.008), _shade(0.22))

	# --- шлем-маска: гранёный купол, козырёк, тёмное забрало и яркая щель.
	var head_y := shoulder_y + 0.145
	_b_prism(body, Vector2(0.150, 0.150) * bulk, Vector2(0.196, 0.188) * bulk,
		0.150, Vector3(0.0, head_y, 0.0), _shade(0.86), 0.34)
	_b_box(body, Vector3(0.212, 0.034, 0.208) * bulk,
		Vector3(0.0, head_y - 0.068, 0.006), _shade(0.66))
	_b_box(body, Vector3(0.150, 0.080, 0.032) * bulk,
		Vector3(0.0, head_y + 0.004, 0.098 * bulk), _shade(0.12))
	_b_box(body, Vector3(0.128, 0.028, 0.020) * bulk,
		Vector3(0.0, head_y + 0.024, 0.116 * bulk), _shade(1.0))
	_b_box(body, Vector3(0.026, 0.078, 0.030) * bulk,
		Vector3(0.0, head_y + 0.008, 0.112 * bulk), _shade(0.26))

	if vet and not elite:
		# Гребень и щёчные пластины ветерана.
		_b_box(body, Vector3(0.030, 0.085, 0.200) * bulk,
			Vector3(0.0, head_y + 0.100, -0.008), _shade(0.95))
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.036, 0.095, 0.120) * bulk,
				Vector3(0.098 * bulk * float(side), head_y - 0.020, 0.040), _shade(0.72))
	if elite:
		# Рога, тяжёлый гребень, решётка забрала и плащ.
		for side in [-1.0, 1.0]:
			_b_cone(body, 0.040, 0.200,
				Vector3(0.105 * bulk * float(side), head_y + 0.105, -0.020),
				_shade(0.94), Vector3(-0.25, 0.0, -0.55 * float(side)), 5)
		_b_box(body, Vector3(0.060, 0.080, 0.215) * bulk,
			Vector3(0.0, head_y + 0.112, -0.010), _shade(0.88))
		# Тёмная нагрудная плита: без табарда торс элиты должен читаться бронёй.
		_b_prism(body, Vector2(0.300, 0.062), Vector2(0.258, 0.052), 0.220,
			Vector3(0.0, 0.660 + lift, 0.128 * bulk), _shade(0.42), 0.34)
		# Плащ двумя плитами: читается за спиной и не стоит как доска.
		_b_box(body, Vector3(0.330, 0.290, 0.050) * bulk,
			Vector3(0.0, 0.620 + lift, -0.150), _shade(0.92), Vector3(0.10, 0.0, 0.0))
		_b_box(body, Vector3(0.300, 0.230, 0.045) * bulk,
			Vector3(0.0, 0.400 + lift, -0.175), _shade(0.78), Vector3(0.16, 0.0, 0.0))

	# --- левая рука: у ополченца держит круглый щит, у старших тиров свободна.
	var arm_l_x := -shoulder_x - 0.020
	_minion_arm(body, bulk, arm_l_x, 0.60, -1.0)
	if not vet:
		_minion_shield(body, bulk, arm_l_x, 0.545 + lift)

	# --- правая рука и оружие.
	_minion_arm(arm_r, bulk, 0.0, 0.66, 1.0)
	_b_box(arm_r, Vector3(0.030, 0.100, 0.016),
		Vector3(0.058, -0.300, 0.055), _shade(1.0), Vector3(0.0, 0.0, 0.18))
	if elite:
		_minion_weapon_greatsword(weapon)
	elif vet:
		_minion_weapon_spear(weapon)
	else:
		_minion_weapon_sword(weapon)

	var out := {
		"hip": hip,
		"shoulder_x": shoulder_x,
		"shoulder_y": shoulder_y,
		"arm_rot": Vector3(-0.34, 0.02, 0.10),
		"weapon_rot": Vector3(0.10, 0.0, 0.18) if vet and not elite else (
			Vector3(-2.00, 0.0, 0.46) if elite else Vector3(-2.04, 0.0, 0.30)),
		"body": _commit(body),
		"arm_r": _commit(arm_r),
		"weapon": _commit(weapon),
	}
	_creep_cache[key] = out
	return out


## Рука от плеча: сужающиеся призмы, тёмный локоть, предплечье и кулак.
## x — смещение в меше (0 для ArmR, −shoulder_x для левой руки в Body).
static func _minion_arm(batch: Array, bulk: float, x: float, tone: float, side: float) -> void:
	_b_prism(batch, Vector2(0.108, 0.118) * bulk, Vector2(0.086, 0.096) * bulk,
		0.170, Vector3(x, -0.085, 0.0), _shade(tone), 0.30)
	_b_box(batch, Vector3(0.090, 0.044, 0.098) * bulk,
		Vector3(x, -0.176, 0.008), JOINT)
	_b_prism(batch, Vector2(0.098, 0.106) * bulk, Vector2(0.082, 0.090) * bulk,
		0.150, Vector3(x, -0.266, 0.008), _shade(tone + 0.10), 0.30)
	_b_box(batch, Vector3(0.088, 0.092, 0.094) * bulk,
		Vector3(x, -0.400, 0.018), _shade(tone + 0.18))
	_b_box(batch, Vector3(0.030, 0.052, 0.042) * bulk,
		Vector3(x - 0.052 * side, -0.398, 0.034), _shade(tone + 0.08))


## Круглый щит: гранёный диск, умбон и крестовина. Висит на левом предплечье.
static func _minion_shield(batch: Array, bulk: float, x: float, y: float) -> void:
	var sx := x - 0.012 * bulk
	_b_cyl(batch, 0.195, 0.205, 0.050, Vector3(sx, y, 0.150),
		_shade(0.90), Vector3(PI * 0.5, 0.0, 0.0), 6)
	_b_box(batch, Vector3(0.085, 0.085, 0.052),
		Vector3(sx, y, 0.182), _shade(0.34))
	_b_box(batch, Vector3(0.030, 0.330, 0.020),
		Vector3(sx, y, 0.180), _shade(0.74))


## Короткий меч ополченца: клинок поднят вперёд, как в боевой стойке.
static func _minion_weapon_sword(batch: Array) -> void:
	var grip := Color(0.26, 0.19, 0.14)
	var steel := Color(0.76, 0.80, 0.88)
	var trim := Color(0.62, 0.50, 0.26)
	_b_cyl(batch, 0.026, 0.030, 0.140, Vector3(0.0, -0.030, 0.0), grip, Vector3.ZERO, 5)
	_b_box(batch, Vector3(0.058, 0.045, 0.058), Vector3(0.0, 0.055, 0.0), trim)
	_b_box(batch, Vector3(0.190, 0.034, 0.052), Vector3(0.0, -0.100, 0.0), trim)
	_b_prism(batch, Vector2(0.076, 0.026), Vector2(0.050, 0.018), 0.330,
		Vector3(0.0, -0.295, 0.006), steel, 0.34)
	_b_cone(batch, 0.031, 0.080, Vector3(0.0, -0.495, 0.006), steel.lightened(0.15),
		Vector3(PI, 0.0, 0.0), 5)


## Копьё ветерана: древко держится за нижнюю треть, остриё высоко над шлемом —
## вертикальное копьё читается сверху и с 3/4, в отличие от направленного в камеру.
static func _minion_weapon_spear(batch: Array) -> void:
	var wood := Color(0.36, 0.26, 0.17)
	var steel := Color(0.74, 0.78, 0.86)
	_b_cyl(batch, 0.020, 0.024, 1.000, Vector3(0.0, 0.250, 0.0), wood, Vector3.ZERO, 5)
	_b_box(batch, Vector3(0.052, 0.100, 0.052), Vector3(0.0, 0.000, 0.0), Color(0.22, 0.16, 0.12))
	_b_box(batch, Vector3(0.048, 0.060, 0.048), Vector3(0.0, 0.650, 0.0), steel.darkened(0.12))
	_b_cone(batch, 0.046, 0.220, Vector3(0.0, 0.790, 0.0), steel, Vector3.ZERO, 5)
	_b_cone(batch, 0.028, 0.100, Vector3(0.0, -0.290, 0.0), steel.darkened(0.20),
		Vector3(PI, 0.0, 0.0), 5)
	for side in [-1.0, 1.0]:
		_b_box(batch, Vector3(0.030, 0.120, 0.018),
			Vector3(0.042 * float(side), 0.600, 0.010), Color(0.72, 0.22, 0.16),
			Vector3(0.0, 0.0, 0.16 * float(side)))


## Двуручник элиты: длинный клинок, широкое перекрестье, навершие, долы.
static func _minion_weapon_greatsword(batch: Array) -> void:
	var grip := Color(0.22, 0.17, 0.14)
	var steel := Color(0.72, 0.76, 0.84)
	var trim := Color(0.58, 0.44, 0.22)
	_b_cyl(batch, 0.030, 0.034, 0.190, Vector3(0.0, -0.040, 0.0), grip, Vector3.ZERO, 5)
	_b_box(batch, Vector3(0.070, 0.055, 0.070), Vector3(0.0, 0.070, 0.0), trim)
	_b_box(batch, Vector3(0.270, 0.042, 0.065), Vector3(0.0, -0.150, 0.0), trim)
	_b_box(batch, Vector3(0.095, 0.560, 0.030), Vector3(0.0, -0.450, 0.008), steel)
	_b_box(batch, Vector3(0.030, 0.480, 0.014), Vector3(0.0, -0.430, 0.028), steel.lightened(0.18))
	_b_cone(batch, 0.052, 0.140, Vector3(0.0, -0.800, 0.008), steel.lightened(0.10),
		Vector3(PI, 0.0, 0.0), 5)


static func build_dummy(visual_root: Node3D, base_color: Color) -> Node3D:
	if visual_root == null:
		return null
	if not _creep_cache.has("dummy"):
		var body := _batch()
		var wood := Color(0.40, 0.27, 0.16)
		var wood_dark := Color(0.28, 0.19, 0.11)
		var straw := Color(0.80, 0.68, 0.36)
		var straw_dark := Color(0.64, 0.51, 0.25)
		var rope := Color(0.62, 0.52, 0.33)
		var paint_red := Color(0.78, 0.24, 0.17)
		var paint_cream := Color(0.90, 0.84, 0.68)
		# --- основание и столб.
		_b_bevel(body, Vector3(0.52, 0.10, 0.52), Vector3(0.0, 0.050, 0.0), wood_dark, 0.025)
		_b_cyl(body, 0.072, 0.090, 1.30, Vector3(0.0, 0.750, -0.02), wood, Vector3.ZERO, 6)
		# --- перекладина-плечи с наконечниками.
		_b_box(body, Vector3(0.92, 0.085, 0.085), Vector3(0.0, 1.060, -0.02), wood)
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.080, 0.115, 0.115),
				Vector3(0.460 * float(side), 1.060, -0.02), wood_dark)
			# соломенные «кисти» рук.
			_b_cone(body, 0.070, 0.170,
				Vector3(0.545 * float(side), 1.060, -0.02), straw,
				Vector3(0.0, 0.0, -PI * 0.5 * float(side)), 5)
		# --- сноп-туловище, обвязка и торчащая солома.
		_b_cyl(body, 0.190, 0.245, 0.540, Vector3(0.0, 0.700, 0.02), straw, Vector3.ZERO, 8)
		_b_cyl(body, 0.250, 0.250, 0.040, Vector3(0.0, 0.500, 0.02), rope, Vector3.ZERO, 8)
		for i in 4:
			var a := TAU * float(i) / 4.0 + PI * 0.25
			_b_box(body, Vector3(0.115, 0.150, 0.045),
				Vector3(cos(a) * 0.175, 0.445, 0.02 + sin(a) * 0.175), straw_dark,
				Vector3(0.0, -a, 0.16))
		# --- мишень на груди: два диска и центр.
		_b_cyl(body, 0.200, 0.200, 0.035, Vector3(0.0, 0.745, 0.225), paint_cream,
			Vector3(PI * 0.5, 0.0, 0.0), 8)
		_b_cyl(body, 0.120, 0.120, 0.040, Vector3(0.0, 0.745, 0.235), paint_red,
			Vector3(PI * 0.5, 0.0, 0.0), 6)
		_b_box(body, Vector3(0.075, 0.075, 0.030), Vector3(0.0, 0.745, 0.252), paint_cream)
		# --- верёвки: два креста на груди и обмотка перекладины.
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.030, 0.480, 0.030),
				Vector3(0.145 * float(side), 0.815, 0.185), rope, Vector3(0.0, 0.0, 0.28 * float(side)))
			_b_box(body, Vector3(0.040, 0.180, 0.040),
				Vector3(0.360 * float(side), 1.060, 0.015), rope)
		# --- соломенная голова с обвязкой и хохолком.
		_b_sphere(body, 0.135, Vector3(0.0, 1.185, 0.0), straw, 5)
		_b_box(body, Vector3(0.260, 0.035, 0.250), Vector3(0.0, 1.135, 0.0), rope)
		_b_cone(body, 0.085, 0.220, Vector3(0.0, 1.360, -0.01), straw_dark, Vector3.ZERO, 5)
		# --- подкосы у основания (держат столб).
		for side in [-1.0, 1.0]:
			_b_box(body, Vector3(0.055, 0.360, 0.055),
				Vector3(0.200 * float(side), 0.190, -0.02), wood_dark,
				Vector3(0.0, 0.0, -0.42 * float(side)))
		_creep_cache["dummy"] = _commit(body)
	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	var pivot := _pivot(root, "BodyPivot", Vector3(0.0, 0.55, 0.0))
	# Манекен — учебный проп: дерево/солома/краска заданы абсолютно.
	_mesh_node(pivot, "Body", _creep_cache["dummy"], Vector3(0.0, -0.55, 0.0), _abs_material())
	return root


static func build_escort(visual_root: Node3D, base_color: Color) -> Node3D:
	if visual_root == null:
		return null
	if not _creep_cache.has("escort"):
		var body := _batch()
		# Походная рака-алтарь: деревянная платформа, колёса, столбы и навес.
		_b_box(body, Vector3(0.72, 0.14, 0.86), Vector3(0.0, 0.34, 0.0), _shade(0.44))
		_b_box(body, Vector3(0.62, 0.26, 0.72), Vector3(0.0, 0.24, 0.0), _shade(0.32))
		for side in [-1.0, 1.0]:
			for front in [-1.0, 1.0]:
				_b_cyl(body, 0.15, 0.15, 0.08, Vector3(0.38 * side, 0.16, 0.30 * front), _shade(0.26), Vector3(0.0, 0.0, PI * 0.5), 8)
				_b_cyl(body, 0.05, 0.05, 0.10, Vector3(0.43 * side, 0.16, 0.30 * front), _shade(0.62), Vector3(0.0, 0.0, PI * 0.5), 6)
		for side in [-1.0, 1.0]:
			for front in [-1.0, 1.0]:
				_b_box(body, Vector3(0.06, 0.58, 0.06), Vector3(0.28 * side, 0.68, 0.32 * front), _shade(0.50))
		_b_box(body, Vector3(0.72, 0.08, 0.78), Vector3(0.0, 0.96, 0.0), _shade(0.56))
		_b_cone(body, 0.52, 0.30, Vector3(0.0, 1.14, 0.0), _shade(0.34), Vector3(0.0, 0.0, 0.0), 4)
		_b_box(body, Vector3(0.52, 0.14, 0.52), Vector3(0.0, 0.48, 0.0), _shade(0.66))
		_creep_cache["escort"] = _commit(body)
	if not _creep_cache.has("escort_glow"):
		var glow := _batch()
		_b_sphere(glow, 0.16, Vector3(0.0, 1.30, 0.0), Color(1.0, 0.86, 0.42), 10)
		_b_torus(glow, 0.24, Vector3(0.0, 1.30, 0.0), Color(1.0, 0.74, 0.28), Vector3(1.0, 0.7, 1.0))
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

	# Колосс — цельный камень; Страж — тёмный камень с багровыми вставками;
	# Оракул — рисованная мантия, каменные стелы и руны.
	var is_colossus := kind == "colossus"
	var body_mat: Material = _stone_material(base_color) if is_colossus else tint_material(base_color)
	var plate_mat: Material
	if kind == "boss":
		plate_mat = _boss_stone_material(base_color)
	elif kind == "oracle":
		plate_mat = _stone_plate_material(base_color)
	else:
		plate_mat = body_mat
	var limb_mat: Material = plate_mat if kind == "boss" else body_mat
	var head_mat: Material = body_mat if kind == "oracle" else plate_mat
	var body_y: float = meshes.get("body_y", 1.2)

	var body_pivot := _pivot(root, "BodyPivot", Vector3(0.0, body_y, 0.0))
	if meshes.has("body"):
		_mesh_node(body_pivot, "Body", meshes["body"], Vector3(0.0, -body_y, 0.0), body_mat)
	if meshes.has("stone"):
		_mesh_node(body_pivot, "BodyStone", meshes["stone"], Vector3(0.0, -body_y, 0.0), plate_mat)
	if meshes.has("glow"):
		_mesh_node(body_pivot, "Glow", meshes["glow"], Vector3(0.0, -body_y, 0.0), _unshaded_material(), false)
	# Голова — отдельный MeshInstance3D с именем Head: _cache_rig вешает на неё
	# кивок/дыхание, а глаза-эмиссия едут дочерним HeadGlow.
	if meshes.has("head"):
		var head_mi := _mesh_node(body_pivot, "Head", meshes["head"],
			Vector3(0.0, float(meshes.get("head_y", body_y + 1.0)) - body_y, float(meshes.get("head_z", 0.0))),
			head_mat)
		if meshes.has("head_glow"):
			_mesh_node(head_mi, "HeadGlow", meshes["head_glow"], Vector3.ZERO, _unshaded_material(), false)

	if meshes.has("arm_l"):
		var al := _pivot(root, "ArmL", meshes.get("arm_pos_l", Vector3(-0.82, 1.78, 0.05)))
		al.rotation.z = -0.10 if kind == "boss" else (-0.07 if is_colossus else 0.0)
		_mesh_node(al, "ArmLMesh", meshes["arm_l"], Vector3.ZERO, limb_mat)
	if meshes.has("arm_r") or meshes.has("arm_r_glow"):
		var ar := _pivot(root, "ArmR", meshes.get("arm_pos_r", Vector3(0.82, 1.78, 0.05)))
		ar.rotation.z = 0.10 if kind == "boss" else (0.10 if is_colossus else 0.0)
		if meshes.has("arm_r"):
			_mesh_node(ar, "ArmRMesh", meshes["arm_r"], Vector3.ZERO, limb_mat)
		if meshes.has("arm_r_glow"):
			_mesh_node(ar, "ArmRGlow", meshes["arm_r_glow"], Vector3.ZERO, _unshaded_material(), false)
	if meshes.has("leg_l"):
		var ll := _pivot(root, "LegL", meshes.get("leg_pos_l", Vector3(-0.5, 1.0, 0.02)))
		if is_colossus:
			ll.rotation.z = -0.04
		_mesh_node(ll, "LegLMesh", meshes["leg_l"], Vector3.ZERO, limb_mat)
	if meshes.has("leg_r"):
		var lr := _pivot(root, "LegR", meshes.get("leg_pos_r", Vector3(0.5, 1.0, 0.02)))
		if is_colossus:
			lr.rotation.z = 0.04
		_mesh_node(lr, "LegRMesh", meshes["leg_r"], Vector3.ZERO, limb_mat)
	if meshes.has("foot_l"):
		var fl := _pivot(root, "FootL", meshes.get("foot_pos_l", Vector3(-0.42, 0.24, 0.08)))
		_mesh_node(fl, "FootLMesh", meshes["foot_l"], Vector3.ZERO, limb_mat)
	if meshes.has("foot_r"):
		var fr := _pivot(root, "FootR", meshes.get("foot_pos_r", Vector3(0.42, 0.24, 0.08)))
		_mesh_node(fr, "FootRMesh", meshes["foot_r"], Vector3.ZERO, limb_mat)
	apply_outline(root, 0.020)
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
	var head := _batch()
	var head_glow := _batch()

	var out := {}
	if kind == "colossus":
		_build_colossus(body, stone, head, head_glow, arm_l, arm_r, arm_r_glow,
			leg_l, leg_r, foot_l, foot_r, glow)
		out["body_y"] = 1.25
		out["head_y"] = 2.42
		out["head_z"] = 0.04
		out["arm_pos_l"] = Vector3(-1.22, 2.28, 0.02)
		out["arm_pos_r"] = Vector3(1.22, 2.28, 0.02)
		out["leg_pos_l"] = Vector3(-0.58, 1.22, 0.02)
		out["leg_pos_r"] = Vector3(0.58, 1.22, 0.02)
		out["foot_pos_l"] = Vector3(-0.60, 0.30, 0.08)
		out["foot_pos_r"] = Vector3(0.60, 0.30, 0.08)
	elif kind == "oracle":
		_build_oracle(body, stone, head, head_glow, arm_l, arm_r, arm_r_glow,
			foot_l, foot_r, glow)
		out["body_y"] = 1.10
		out["head_y"] = 1.80
		out["head_z"] = 0.02
		out["arm_pos_l"] = Vector3(-0.46, 1.70, 0.02)
		out["arm_pos_r"] = Vector3(0.46, 1.70, 0.02)
		out["foot_pos_l"] = Vector3(-0.20, 0.12, 0.42)
		out["foot_pos_r"] = Vector3(0.20, 0.12, 0.42)
	else:
		_build_boss_guardian(body, stone, head, head_glow, arm_l, arm_r, arm_r_glow,
			leg_l, leg_r, foot_l, foot_r, glow)
		out["body_y"] = 1.2
		out["head_y"] = 2.42
		out["head_z"] = 0.04
		out["arm_pos_l"] = Vector3(-1.12, 2.12, 0.02)
		out["arm_pos_r"] = Vector3(1.12, 2.12, 0.02)
		out["leg_pos_l"] = Vector3(-0.42, 1.10, 0.02)
		out["leg_pos_r"] = Vector3(0.42, 1.10, 0.02)
		out["foot_pos_l"] = Vector3(-0.44, 0.26, 0.08)
		out["foot_pos_r"] = Vector3(0.44, 0.26, 0.08)

	var bm := _commit(body)
	if bm != null:
		out["body"] = bm
	var hm := _commit(head)
	if hm != null:
		out["head"] = hm
	var hgm := _commit(head_glow)
	if hgm != null:
		out["head_glow"] = hgm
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


## Страж (kind "boss"): широкий каменный торс из слоистых плит с фасками,
## тяжёлые наплечники, голова-шлем с рогами и угольными глазами, пояс с
## багровым передником, тяжёлая правая рука с каменным кливером.
static func _build_boss_guardian(
	body: Array, stone: Array, head: Array, head_glow: Array,
	arm_l: Array, arm_r: Array, arm_r_glow: Array,
	leg_l: Array, leg_r: Array, foot_l: Array, foot_r: Array, glow: Array
) -> void:
	# --- ступни-сапоги: широкая база, манжета, носок, мох.
	for side in [-1.0, 1.0]:
		var f: Array = foot_l if side < 0.0 else foot_r
		_b_bevel(f, Vector3(0.54, 0.26, 0.78), Vector3(0.0, -0.13, 0.14), _shade(0.42), 0.07)
		_b_bevel(f, Vector3(0.48, 0.20, 0.30), Vector3(0.0, -0.11, 0.54), _shade(0.66), 0.05)
		_b_cyl(f, 0.23, 0.28, 0.30, Vector3(0.0, 0.10, 0.02), _shade(0.58), Vector3.ZERO, 10)
		_b_bevel(f, Vector3(0.28, 0.06, 0.24), Vector3(0.10 * side, 0.03, 0.16), MOSS_BRIGHT, 0.02)

	# --- ноги: бедро, колено, голень; тёмные суставы между плитами.
	for side in [-1.0, 1.0]:
		var lg: Array = leg_l if side < 0.0 else leg_r
		_b_sphere(lg, 0.19, Vector3(0.0, 0.04, 0.02), JOINT, 8)
		_b_bevel(lg, Vector3(0.44, 0.46, 0.46), Vector3(0.0, -0.17, 0.02), _shade(0.76), 0.07)
		_b_bevel(lg, Vector3(0.36, 0.28, 0.12), Vector3(0.0, -0.16, 0.27), _shade(0.96), 0.04)
		_b_sphere(lg, 0.16, Vector3(0.0, -0.44, 0.03), JOINT, 8)
		_b_bevel(lg, Vector3(0.30, 0.15, 0.20), Vector3(0.0, -0.42, 0.23), _shade(0.90), 0.04)
		_b_cyl(lg, 0.14, 0.20, 0.32, Vector3(0.0, -0.63, 0.02), _shade(0.68), Vector3.ZERO, 10)
		_b_bevel(lg, Vector3(0.28, 0.26, 0.12), Vector3(0.0, -0.65, 0.23), _shade(0.88), 0.04)
		_b_sphere(lg, 0.115, Vector3(0.0, -0.83, 0.02), JOINT, 8)

	# --- таз, пояс, набедренник и багровая ткань между плитами.
	_b_bevel(stone, Vector3(1.04, 0.44, 0.74), Vector3(0.0, 1.30, 0.0), _shade(0.56), 0.08)
	_b_bevel(stone, Vector3(0.86, 0.26, 0.64), Vector3(0.0, 1.10, 0.02), _shade(0.40), 0.06)
	_b_bevel(stone, Vector3(1.12, 0.18, 0.80), Vector3(0.0, 1.47, 0.0), _shade(0.32), 0.05)
	_b_bevel(body, Vector3(0.98, 0.10, 0.76), Vector3(0.0, 1.37, 0.0), _shade(0.95), 0.03)
	_b_bevel(body, Vector3(0.40, 0.48, 0.10), Vector3(0.0, 1.18, 0.37), _shade(1.0), 0.03)
	_b_bevel(body, Vector3(0.28, 0.24, 0.08), Vector3(0.0, 0.94, 0.42), _shade(0.78), 0.03, Vector3(0.16, 0.0, 0.0))
	# Багровые подвесы на бёдрах — читаемый цветовой акцент снизу.
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.18, 0.42, 0.46), Vector3(0.60 * side, 1.18, 0.02), _shade(0.86), 0.04, Vector3(0.0, 0.0, -0.10 * side))

	# --- живот: два слоя плит + крупная центральная пластина.
	for i in 2:
		var w := 0.80 + 0.11 * float(i)
		_b_bevel(stone, Vector3(w, 0.15, 0.62 + 0.02 * float(i)), Vector3(0.0, 1.62 + 0.20 * float(i), 0.02), _shade(0.62 + 0.07 * float(i)), 0.05)
	_b_bevel(stone, Vector3(0.46, 0.40, 0.14), Vector3(0.0, 1.72, 0.35), _shade(0.92), 0.05)

	# --- грудь: широкий блок, две нагрудные плиты, ключица, спина и хребет.
	_b_bevel(stone, Vector3(1.44, 0.54, 0.82), Vector3(0.0, 2.07, 0.0), _shade(0.80), 0.10)
	# Багровая подкладка под нагрудными плитами.
	_b_bevel(body, Vector3(1.12, 0.20, 0.12), Vector3(0.0, 1.92, 0.42), _shade(0.95), 0.03)
	_b_bevel(stone, Vector3(0.16, 0.54, 0.12), Vector3(0.0, 2.05, 0.46), _shade(0.38), 0.03)
	for side in [-1.0, 1.0]:
		_b_bevel(stone, Vector3(0.58, 0.44, 0.18), Vector3(0.34 * side, 2.09, 0.40), _shade(1.0), 0.05, Vector3(0.0, 0.14 * side, 0.05 * side))
		_b_bevel(body, Vector3(0.12, 0.34, 0.10), Vector3(0.66 * side, 2.06, 0.47), _shade(1.0), 0.03)
	_b_bevel(stone, Vector3(1.16, 0.16, 0.24), Vector3(0.0, 2.31, 0.26), _shade(0.90), 0.05)
	_b_bevel(stone, Vector3(1.14, 0.64, 0.22), Vector3(0.0, 2.06, -0.40), _shade(0.58), 0.06)
	for i in 2:
		_b_cone(stone, 0.10, 0.30, Vector3(0.0, 1.66 + 0.30 * float(i), -0.55), _shade(0.54 - 0.04 * float(i)), Vector3(-1.1, 0.0, 0.0), 7)

	# --- плечи: валуны-наплечники, шипы, мох, потёртости.
	for side in [-1.0, 1.0]:
		_b_bevel(stone, Vector3(0.66, 0.40, 0.78), Vector3(0.99 * side, 2.24, 0.0), _shade(0.72), 0.10, Vector3(0.0, 0.0, 0.16 * side))
		_b_bevel(stone, Vector3(0.60, 0.14, 0.72), Vector3(1.03 * side, 2.44, 0.0), _shade(0.95), 0.05, Vector3(0.0, 0.0, 0.14 * side))
		_b_cone(stone, 0.12, 0.44, Vector3(1.22 * side, 2.38, -0.02), _shade(0.80), Vector3(0.0, 0.0, -1.0 * side), 7)
		_b_bevel(stone, Vector3(0.26, 0.05, 0.30), Vector3(1.0 * side, 2.50, 0.02), MOSS_BRIGHT, 0.02)
		_b_bevel(stone, Vector3(0.18, 0.05, 0.14), Vector3(0.34 * side, 2.32, 0.50), _shade(1.0), 0.02)

	# --- шея и багровый ворот.
	_b_cyl(stone, 0.16, 0.20, 0.22, Vector3(0.0, 2.37, 0.03), JOINT, Vector3.ZERO, 8)
	_b_bevel(body, Vector3(0.50, 0.14, 0.36), Vector3(0.0, 2.30, 0.07), _shade(0.90), 0.03)

	# --- голова-шлем (локальные координаты от пивота Head у основания шеи).
	_b_bevel(head, Vector3(0.38, 0.17, 0.36), Vector3(0.0, 0.06, 0.06), _shade(0.44), 0.04)
	_b_bevel(head, Vector3(0.52, 0.34, 0.46), Vector3(0.0, 0.22, 0.04), _shade(0.86), 0.08)
	_b_bevel(head, Vector3(0.56, 0.14, 0.44), Vector3(0.0, 0.35, 0.09), _shade(0.64), 0.04, Vector3(-0.10, 0.0, 0.0))
	_b_bevel(head, Vector3(0.13, 0.18, 0.36), Vector3(0.0, 0.36, 0.02), _shade(0.80), 0.03)
	_b_box(head, Vector3(0.42, 0.09, 0.05), Vector3(0.0, 0.21, 0.265), JOINT)
	for side in [-1.0, 1.0]:
		_b_bevel(head, Vector3(0.11, 0.24, 0.26), Vector3(0.28 * side, 0.18, 0.06), _shade(0.58), 0.03)
		_b_cyl(head, 0.045, 0.095, 0.24, Vector3(0.32 * side, 0.30, 0.02), Color(0.86, 0.80, 0.66), Vector3(0.0, 0.0, -0.9 * side), 7)
		_b_cone(head, 0.07, 0.28, Vector3(0.47 * side, 0.37, -0.01), Color(0.92, 0.86, 0.72), Vector3(0.0, 0.0, -1.1 * side), 7)
	_b_sphere(head_glow, 0.048, Vector3(0.11, 0.215, 0.285), BOSS_EMBER, 7)
	_b_sphere(head_glow, 0.048, Vector3(-0.11, 0.215, 0.285), BOSS_EMBER, 7)
	_b_box(head_glow, Vector3(0.34, 0.022, 0.02), Vector3(0.0, 0.215, 0.30), Color(1.0, 0.42, 0.16))
	_b_sphere(head_glow, 0.022, Vector3(0.0, 0.31, 0.30), Color(1.0, 0.36, 0.14), 5)

	# --- правая рука: тяжёлый кулак с каменным кливером.
	_b_sphere(arm_r, 0.20, Vector3.ZERO, JOINT, 8)
	_b_cyl(arm_r, 0.19, 0.22, 0.36, Vector3(0.0, -0.22, 0.01), _shade(0.78), Vector3.ZERO, 12)
	_b_bevel(arm_r, Vector3(0.38, 0.28, 0.44), Vector3(0.05, -0.20, 0.0), _shade(0.90), 0.05)
	_b_sphere(arm_r, 0.16, Vector3(0.0, -0.44, 0.02), JOINT, 8)
	_b_cyl(arm_r, 0.24, 0.24, 0.08, Vector3(0.0, -0.52, 0.02), JOINT, Vector3.ZERO, 12)
	_b_bevel(arm_r, Vector3(0.44, 0.44, 0.46), Vector3(0.0, -0.68, 0.02), _shade(0.84), 0.07)
	_b_bevel(arm_r, Vector3(0.36, 0.30, 0.14), Vector3(0.0, -0.66, 0.28), _shade(0.98), 0.04)
	_b_cyl(arm_r, 0.20, 0.20, 0.10, Vector3(0.0, -0.92, 0.02), JOINT, Vector3.ZERO, 12)
	_b_bevel(arm_r, Vector3(0.48, 0.36, 0.46), Vector3(0.0, -1.08, 0.05), _shade(0.66), 0.07)
	for i in 2:
		_b_bevel(arm_r, Vector3(0.11, 0.13, 0.13), Vector3(-0.10 + 0.20 * float(i), -1.22, 0.22), _shade(0.96), 0.02)
	# Кливер: широкое каменное лезвие в плоскости X-Y, читается и спереди, и сверху.
	_b_bevel(arm_r, Vector3(0.60, 0.66, 0.16), Vector3(0.12, -1.30, 0.34), _shade(0.94), 0.05, Vector3(0.18, 0.0, -0.16))
	_b_bevel(arm_r, Vector3(0.50, 0.22, 0.13), Vector3(0.18, -1.63, 0.40), _shade(1.0), 0.04, Vector3(0.18, 0.0, -0.16))
	_b_bevel(arm_r, Vector3(0.10, 0.14, 0.20), Vector3(0.20, -0.70, 0.06), MOSS_BRIGHT, 0.02)

	# --- левая рука: легче, с когтями.
	_b_sphere(arm_l, 0.19, Vector3.ZERO, JOINT, 8)
	_b_cyl(arm_l, 0.17, 0.20, 0.34, Vector3(0.0, -0.21, 0.01), _shade(0.76), Vector3.ZERO, 12)
	_b_bevel(arm_l, Vector3(0.34, 0.26, 0.40), Vector3(-0.04, -0.19, 0.0), _shade(0.88), 0.05)
	_b_sphere(arm_l, 0.15, Vector3(0.0, -0.42, 0.02), JOINT, 8)
	_b_cyl(arm_l, 0.22, 0.22, 0.07, Vector3(0.0, -0.50, 0.02), JOINT, Vector3.ZERO, 12)
	_b_bevel(arm_l, Vector3(0.38, 0.40, 0.40), Vector3(0.0, -0.64, 0.02), _shade(0.82), 0.06)
	_b_cyl(arm_l, 0.17, 0.17, 0.09, Vector3(0.0, -0.86, 0.02), JOINT, Vector3.ZERO, 12)
	_b_bevel(arm_l, Vector3(0.38, 0.32, 0.40), Vector3(0.0, -1.00, 0.04), _shade(0.66), 0.06)
	for i in 2:
		_b_cone(arm_l, 0.045, 0.22, Vector3(-0.06 + 0.12 * float(i), -1.20, 0.16), _shade(0.92), Vector3(PI, 0.0, 0.0), 6)

	# --- угли: трещины в груди и поясе, руны наплечников.
	_b_seg(glow, Vector3(0.02, 1.58, 0.44), Vector3(-0.08, 1.80, 0.44), 0.035, BOSS_EMBER)
	_b_seg(glow, Vector3(-0.08, 1.80, 0.44), Vector3(0.10, 1.98, 0.47), 0.030, BOSS_EMBER)
	_b_seg(glow, Vector3(0.10, 1.98, 0.47), Vector3(0.30, 2.12, 0.50), 0.024, BOSS_EMBER)
	_b_seg(glow, Vector3(-0.02, 1.72, 0.44), Vector3(-0.30, 1.62, 0.42), 0.022, BOSS_EMBER)
	_b_seg(glow, Vector3(0.04, 1.30, 0.38), Vector3(0.0, 1.12, 0.40), 0.028, BOSS_EMBER)
	_b_sphere(glow, 0.075, Vector3(0.0, 1.47, 0.48), BOSS_EMBER, 6)
	for side in [-1.0, 1.0]:
		_b_seg(glow, Vector3(0.84 * side, 2.51, -0.02), Vector3(1.10 * side, 2.51, 0.14), 0.028, BOSS_EMBER)
		_b_seg(glow, Vector3(1.10 * side, 2.51, 0.14), Vector3(1.16 * side, 2.47, 0.30), 0.022, BOSS_EMBER)

	# Трещины на правой руке едут вместе с ArmR.
	_b_seg(arm_r_glow, Vector3(0.0, -0.60, 0.30), Vector3(0.06, -0.80, 0.30), 0.026, BOSS_EMBER)
	_b_seg(arm_r_glow, Vector3(0.06, -0.80, 0.30), Vector3(-0.04, -0.92, 0.28), 0.022, BOSS_EMBER)
	_b_seg(arm_r_glow, Vector3(0.02, -1.22, 0.43), Vector3(0.16, -1.48, 0.43), 0.030, BOSS_EMBER)
	_b_seg(arm_r_glow, Vector3(0.16, -1.48, 0.43), Vector3(0.30, -1.60, 0.40), 0.022, Color(1.0, 0.66, 0.24))
	_b_sphere(arm_r_glow, 0.05, Vector3(-0.15, -1.10, 0.28), BOSS_EMBER, 7)


## Оракул: длинная мантия-конус со складками, капюшон, посох с кристаллом,
## парящие кольца рун и каменные стелы. Опирается на пивоты ArmL/R и Head.
static func _build_oracle(
	body: Array, stone: Array, head: Array, head_glow: Array,
	arm_l: Array, arm_r: Array, arm_r_glow: Array,
	foot_l: Array, foot_r: Array, glow: Array
) -> void:
	# --- мантия: узкий высокий конус из четырёх ярусов, кромки и складки.
	_b_cyl(body, 0.44, 0.66, 0.52, Vector3(0.0, 0.28, 0.0), _shade(0.46), Vector3.ZERO, 12)
	_b_cyl(body, 0.38, 0.56, 0.46, Vector3(0.0, 0.74, 0.0), _shade(0.58), Vector3.ZERO, 12)
	_b_cyl(body, 0.34, 0.47, 0.36, Vector3(0.0, 1.14, 0.0), _shade(0.72), Vector3.ZERO, 12)
	_b_cyl(body, 0.32, 0.40, 0.22, Vector3(0.0, 1.42, 0.0), _shade(0.82), Vector3.ZERO, 12)
	_b_cyl(body, 0.66, 0.66, 0.07, Vector3(0.0, 0.05, 0.0), _shade(0.30), Vector3.ZERO, 12)
	_b_cyl(body, 0.55, 0.55, 0.06, Vector3(0.0, 0.52, 0.0), _shade(0.40), Vector3.ZERO, 12)
	_b_cyl(body, 0.45, 0.45, 0.05, Vector3(0.0, 0.98, 0.0), _shade(0.50), Vector3.ZERO, 12)
	for i in 8:
		var a := TAU * float(i) / 8.0 + 0.15
		var p := Vector3(cos(a) * 0.56, 0.42, sin(a) * 0.56)
		_b_bevel(body, Vector3(0.09, 0.66, 0.06), p, _shade(0.72 if i % 2 == 0 else 0.56), 0.025, Vector3(0.0, -a, 0.0))

	# --- передник с вышивкой и пояс.
	_b_bevel(body, Vector3(0.32, 1.02, 0.06), Vector3(0.0, 0.80, 0.57), _shade(0.96), 0.03, Vector3(-0.12, 0.0, 0.0))
	_b_bevel(body, Vector3(0.40, 0.12, 0.08), Vector3(0.0, 1.28, 0.47), _shade(1.0), 0.03)
	_b_bevel(body, Vector3(0.07, 0.42, 0.015), Vector3(-0.055, 0.92, 0.595), _shade(0.78), 0.01, Vector3(-0.12, 0.0, 0.0))
	_b_bevel(body, Vector3(0.07, 0.30, 0.015), Vector3(0.065, 0.80, 0.593), _shade(0.78), 0.01, Vector3(-0.12, 0.0, 0.0))

	# --- торс, нагрудник, пояс с медальоном.
	_b_bevel(body, Vector3(0.56, 0.42, 0.38), Vector3(0.0, 1.54, 0.0), _shade(0.80), 0.06)
	_b_bevel(body, Vector3(0.44, 0.28, 0.12), Vector3(0.0, 1.56, 0.21), _shade(0.98), 0.04)
	_b_bevel(body, Vector3(0.60, 0.10, 0.40), Vector3(0.0, 1.36, 0.0), _shade(0.62), 0.02)
	_b_cyl(body, 0.08, 0.08, 0.05, Vector3(0.0, 1.36, 0.22), _shade(0.95), Vector3(PI * 0.5, 0.0, 0.0), 9)

	# --- мантия-накидка на плечах.
	_b_bevel(body, Vector3(0.62, 0.20, 0.48), Vector3(0.0, 1.70, 0.0), _shade(0.94), 0.05, Vector3(0.05, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		_b_bevel(body, Vector3(0.62, 0.16, 0.46), Vector3(0.30 * side, 1.71, 0.0), _shade(0.88), 0.04, Vector3(0.0, 0.0, 0.16 * side))
		_b_bevel(body, Vector3(0.26, 0.18, 0.38), Vector3(0.52 * side, 1.68, 0.0), _shade(0.74), 0.04, Vector3(0.0, 0.0, 0.28 * side))
		_b_bevel(body, Vector3(0.10, 0.10, 0.16), Vector3(0.44 * side, 1.60, 0.20), _shade(1.0), 0.02)

	# --- подол: маленькие сандалии чуть выглядывают из-под мантии.
	for side in [-1.0, 1.0]:
		var f: Array = foot_l if side < 0.0 else foot_r
		_b_bevel(f, Vector3(0.20, 0.12, 0.30), Vector3(0.0, -0.06, 0.10), _shade(0.50), 0.03)
		_b_bevel(f, Vector3(0.14, 0.06, 0.10), Vector3(0.0, -0.08, 0.28), _shade(0.80), 0.02)

	# --- капюшон и лицо (локальные координаты от пивота Head).
	_b_rock(head, 0.30, Vector3(0.0, 0.15, -0.01), _shade(0.70), Vector3(1.02, 1.12, 1.0), Vector3.ZERO, 10)
	_b_cone(head, 0.19, 0.52, Vector3(0.0, 0.42, -0.09), _shade(0.88), Vector3(0.28, 0.0, 0.0), 8)
	_b_box(head, Vector3(0.22, 0.20, 0.06), Vector3(0.0, 0.12, 0.27), Color(0.05, 0.02, 0.08))
	for side in [-1.0, 1.0]:
		_b_bevel(head, Vector3(0.14, 0.34, 0.14), Vector3(0.27 * side, 0.06, 0.05), _shade(0.58), 0.03, Vector3(0.0, 0.30 * side, 0.0))
		_b_bevel(head, Vector3(0.10, 0.12, 0.08), Vector3(0.24 * side, 0.26, 0.20), _shade(0.84), 0.02, Vector3(0.0, 0.0, -0.3 * side))
	_b_bevel(head, Vector3(0.34, 0.06, 0.14), Vector3(0.0, 0.31, 0.21), _shade(1.0), 0.02)
	_b_bevel(head, Vector3(0.14, 0.24, 0.05), Vector3(0.0, -0.06, 0.20), _shade(0.50), 0.02)
	_b_bevel(head, Vector3(0.30, 0.42, 0.10), Vector3(0.0, -0.10, -0.25), _shade(0.54), 0.03, Vector3(-0.20, 0.0, 0.0))
	_b_sphere(head_glow, 0.042, Vector3(0.068, 0.145, 0.295), RUNE_VIOLET, 7)
	_b_sphere(head_glow, 0.042, Vector3(-0.068, 0.145, 0.295), RUNE_VIOLET, 7)
	_b_sphere(head_glow, 0.030, Vector3(0.0, 0.27, 0.255), Color(0.95, 0.80, 1.0), 7)

	# --- рукава (плечо → широкая манжета) и кисти.
	for side in [-1.0, 1.0]:
		var arm: Array = arm_l if side < 0.0 else arm_r
		_b_bevel(arm, Vector3(0.30, 0.22, 0.34), Vector3(0.0, -0.10, 0.0), _shade(0.90), 0.04)
		_b_cyl(arm, 0.10, 0.13, 0.34, Vector3(0.0, -0.24, 0.0), _shade(0.72), Vector3.ZERO, 10)
		_b_cyl(arm, 0.20, 0.11, 0.36, Vector3(0.0, -0.46, 0.02), _shade(0.58), Vector3.ZERO, 10)
		_b_bevel(arm, Vector3(0.24, 0.08, 0.26), Vector3(0.0, -0.60, 0.02), _shade(0.96), 0.03)
		_b_sphere(arm, 0.075, Vector3(0.0, -0.67, 0.04), Color(0.92, 0.80, 0.66), 8)

	# --- посох в правой руке: древко, обмотка, держатель и кристалл.
	_b_cyl(arm_r, 0.048, 0.060, 1.90, Vector3(0.10, -0.15, 0.12), Color(0.24, 0.16, 0.30), Vector3.ZERO, 8)
	for i in 4:
		_b_cyl(arm_r, 0.085, 0.085, 0.06, Vector3(0.10, -0.80 + 0.28 * float(i), 0.12), Color(0.80, 0.66, 0.34), Vector3.ZERO, 8)
	for i in 3:
		var a := TAU * float(i) / 3.0
		_b_bevel(arm_r, Vector3(0.06, 0.26, 0.06), Vector3(0.10 + cos(a) * 0.13, 0.76, 0.12 + sin(a) * 0.13), _shade(0.86), 0.02, Vector3(0.0, 0.0, cos(a) * 0.38))
	_b_cone(arm_r, 0.17, 0.38, Vector3(0.10, 0.92, 0.12), Color(0.44, 0.32, 0.52), Vector3.ZERO, 6)
	_b_cone(arm_r, 0.17, 0.28, Vector3(0.10, 0.92, 0.12), Color(0.38, 0.26, 0.46), Vector3(PI, 0.0, 0.0), 6)
	_b_bevel(arm_r, Vector3(0.05, 0.17, 0.05), Vector3(0.01, 1.06, 0.10), _shade(0.92), 0.01, Vector3(0.0, 0.0, 0.4))
	_b_bevel(arm_r, Vector3(0.05, 0.14, 0.05), Vector3(0.20, 1.02, 0.15), _shade(0.84), 0.01, Vector3(0.0, 0.0, -0.5))
	_b_sphere(arm_r_glow, 0.13, Vector3(0.10, 0.90, 0.12), Color(0.92, 0.72, 1.0), 8)
	_b_sphere(arm_r_glow, 0.045, Vector3(0.01, 1.07, 0.10), RUNE_VIOLET, 6)
	_b_sphere(arm_r_glow, 0.040, Vector3(0.20, 1.03, 0.15), RUNE_VIOLET, 6)

	# --- обломки каменных стел: парят у плеч и пояса, на гранях — руны.
	var shards := [
		[Vector3(0.78, 1.98, -0.06), Vector3(0.16, 0.44, 0.10), Vector3(0.10, 0.35, 0.24)],
		[Vector3(-0.76, 1.78, -0.10), Vector3(0.13, 0.34, 0.09), Vector3(-0.12, -0.45, -0.20)],
		[Vector3(0.66, 1.44, -0.20), Vector3(0.11, 0.26, 0.08), Vector3(0.22, 0.55, 0.32)],
		[Vector3(-0.62, 1.20, -0.24), Vector3(0.10, 0.22, 0.07), Vector3(0.18, -0.35, 0.30)],
	]
	for s in shards:
		var p: Vector3 = s[0]
		var sz: Vector3 = s[1]
		var rot: Vector3 = s[2]
		_b_bevel(stone, sz, p, _shade(0.84), 0.02, rot)
		_b_box(glow, Vector3(0.035, sz.y * 0.45, 0.02), p + Vector3(0.0, 0.02, sz.z * 0.55), RUNE_GLYPH, rot)

	# --- парящие кольца рун и кристалл на груди.
	_b_rune_ring(glow, 0.60, 1.28, RUNE_GLYPH, 0.10, 18, 0.085)
	_b_rune_ring(glow, 0.52, 2.08, RUNE_GLYPH, -0.08, 16, 0.075)
	_b_cone(glow, 0.09, 0.24, Vector3(0.0, 1.60, 0.25), Color(0.94, 0.80, 1.0), Vector3.ZERO, 5)
	_b_cone(glow, 0.09, 0.16, Vector3(0.0, 1.60, 0.25), RUNE_VIOLET, Vector3(PI, 0.0, 0.0), 5)


## Колосс: гора из слоистых плит. Широкие наплечники и огромные предплечья
## читаются сверху как горный массив с руками, светящееся ядро — центр масс.
static func _build_colossus(
	body: Array, stone: Array, head: Array, head_glow: Array,
	arm_l: Array, arm_r: Array, arm_r_glow: Array,
	leg_l: Array, leg_r: Array, foot_l: Array, foot_r: Array, glow: Array
) -> void:
	# --- ступни-«сапоги»: основание, носок, пятка, манжета, пальцы, мох.
	for side in [-1.0, 1.0]:
		var f: Array = foot_l if side < 0.0 else foot_r
		_b_bevel(f, Vector3(0.70, 0.32, 0.94), Vector3(0.0, -0.15, 0.16), _shade(0.50), 0.09)
		_b_bevel(f, Vector3(0.60, 0.26, 0.34), Vector3(0.0, -0.13, 0.64), _shade(0.72), 0.07)
		_b_bevel(f, Vector3(0.52, 0.30, 0.30), Vector3(0.0, -0.14, -0.24), _shade(0.36), 0.07)
		_b_cyl(f, 0.30, 0.36, 0.36, Vector3(0.0, 0.13, 0.02), _shade(0.62), Vector3.ZERO, 12)
		_b_bevel(f, Vector3(0.48, 0.26, 0.18), Vector3(0.0, 0.16, 0.30), _shade(0.88), 0.05)
		for i in 2:
			_b_bevel(f, Vector3(0.16, 0.14, 0.22), Vector3(-0.15 + 0.30 * float(i), -0.13, 0.78), _shade(0.92), 0.03)
		_b_bevel(f, Vector3(0.30, 0.06, 0.26), Vector3(0.15 * side, 0.02, 0.14), MOSS_BRIGHT, 0.02)

	# --- ноги: валуны-бёдра, тёмные суставы, голени с накладками.
	for side in [-1.0, 1.0]:
		var lg: Array = leg_l if side < 0.0 else leg_r
		_b_sphere(lg, 0.24, Vector3(0.0, 0.06, 0.02), JOINT, 8)
		_b_bevel(lg, Vector3(0.56, 0.52, 0.58), Vector3(0.0, -0.18, 0.02), _shade(0.76), 0.09)
		_b_bevel(lg, Vector3(0.42, 0.34, 0.12), Vector3(0.0, -0.16, 0.30), _shade(0.98), 0.05)
		_b_bevel(lg, Vector3(0.18, 0.38, 0.46), Vector3(0.30 * side, -0.16, 0.0), _shade(0.66), 0.05)
		_b_sphere(lg, 0.21, Vector3(0.0, -0.48, 0.03), JOINT, 8)
		_b_bevel(lg, Vector3(0.36, 0.18, 0.26), Vector3(0.0, -0.45, 0.28), _shade(0.90), 0.04)
		_b_cyl(lg, 0.20, 0.27, 0.40, Vector3(0.0, -0.70, 0.02), _shade(0.72), Vector3.ZERO, 12)
		_b_bevel(lg, Vector3(0.34, 0.30, 0.12), Vector3(0.0, -0.72, 0.26), _shade(0.94), 0.04)
		_b_bevel(lg, Vector3(0.28, 0.24, 0.10), Vector3(0.0, -0.72, -0.24), _shade(0.50), 0.04)
		_b_bevel(lg, Vector3(0.22, 0.10, 0.16), Vector3(0.16 * side, -0.24, 0.34), MOSS_LIGHT, 0.02)
		_b_sphere(lg, 0.15, Vector3(0.0, -0.92, 0.02), JOINT, 8)

	# --- таз, пояс, тёмный шов.
	_b_bevel(stone, Vector3(1.36, 0.50, 0.98), Vector3(0.0, 1.36, 0.0), _shade(0.60), 0.10)
	_b_bevel(stone, Vector3(1.12, 0.28, 0.84), Vector3(0.0, 1.14, 0.02), _shade(0.46), 0.07)
	_b_bevel(stone, Vector3(1.28, 0.20, 0.94), Vector3(0.0, 1.56, 0.0), _shade(0.36), 0.06)
	_b_bevel(stone, Vector3(0.50, 0.22, 0.12), Vector3(0.0, 1.54, 0.51), _shade(0.90), 0.04)
	_b_box(stone, Vector3(1.06, 0.14, 0.80), Vector3(0.0, 1.66, 0.0), JOINT)
	# --- грудь: широкий блок, два ряда брюшных плит, ключица.
	_b_bevel(stone, Vector3(1.50, 0.72, 1.02), Vector3(0.0, 2.02, 0.0), _shade(0.80), 0.12)
	for row in 2:
		for col in [-1.0, 1.0]:
			_b_bevel(stone, Vector3(0.52, 0.26, 0.14), Vector3(0.27 * col, 1.80 + 0.20 * float(row), 0.46 - 0.05 * float(row)), _shade(0.86 + 0.05 * float(row)), 0.04)
	_b_bevel(stone, Vector3(0.14, 0.44, 0.12), Vector3(0.0, 1.94, 0.47), _shade(0.40), 0.03)
	for side in [-1.0, 1.0]:
		_b_bevel(stone, Vector3(0.60, 0.50, 0.20), Vector3(0.40 * side, 2.06, 0.47), _shade(1.0), 0.05, Vector3(0.0, 0.12 * side, 0.16 * side))
	_b_bevel(stone, Vector3(1.30, 0.20, 0.86), Vector3(0.0, 2.36, 0.0), _shade(0.90), 0.06)

	# --- спина-горб: главная масса сверху + хребет из плит.
	_b_bevel(stone, Vector3(1.50, 0.85, 0.60), Vector3(0.0, 1.98, -0.34), _shade(0.62), 0.14)
	for i in 3:
		_b_bevel(stone, Vector3(0.34, 0.24, 0.16), Vector3(0.0, 1.74 + 0.26 * float(i), -0.63), _shade(0.54 - 0.05 * float(i)), 0.03, Vector3(-0.45, 0.0, 0.0))
	_b_bevel(stone, Vector3(0.30, 0.10, 0.30), Vector3(0.0, 2.38, -0.52), MOSS_BRIGHT, 0.02)

	# --- плечи: валуны, плиты, шипы, мох и парящие обломки рун.
	for side in [-1.0, 1.0]:
		_b_sphere(stone, 0.26, Vector3(0.92 * side, 2.20, 0.02), JOINT, 8)
		_b_bevel(stone, Vector3(0.80, 0.48, 0.88), Vector3(1.06 * side, 2.34, 0.0), _shade(0.74), 0.12, Vector3(0.0, 0.0, 0.18 * side))
		_b_bevel(stone, Vector3(0.72, 0.16, 0.82), Vector3(1.10 * side, 2.57, 0.0), _shade(0.96), 0.06, Vector3(0.0, 0.0, 0.16 * side))
		_b_cone(stone, 0.15, 0.50, Vector3(1.36 * side, 2.50, -0.02), _shade(0.80), Vector3(0.0, 0.0, -1.0 * side), 7)
		_b_bevel(stone, Vector3(0.42, 0.06, 0.46), Vector3(1.06 * side, 2.63, 0.02), MOSS_BRIGHT, 0.02)
		_b_bevel(stone, Vector3(0.22, 0.05, 0.24), Vector3(0.92 * side, 2.63, -0.22), MOSS_LIGHT, 0.015)
		_b_bevel(stone, Vector3(0.16, 0.18, 0.08), Vector3(1.30 * side, 2.20, -0.40), _shade(0.88), 0.02, Vector3(0.3, 0.5 * side, 0.4))
		_b_bevel(stone, Vector3(0.12, 0.14, 0.07), Vector3(1.22 * side, 2.05, -0.46), _shade(0.76), 0.02, Vector3(-0.2, 0.7 * side, 0.1))

	# --- шея и голова с надбровной плитой и короной обломков.
	_b_cyl(stone, 0.22, 0.26, 0.26, Vector3(0.0, 2.46, 0.04), JOINT, Vector3.ZERO, 8)
	_b_bevel(head, Vector3(0.34, 0.16, 0.34), Vector3(0.0, 0.04, 0.05), _shade(0.50), 0.04)
	_b_bevel(head, Vector3(0.46, 0.32, 0.46), Vector3(0.0, 0.16, 0.04), _shade(0.84), 0.08)
	_b_bevel(head, Vector3(0.54, 0.14, 0.44), Vector3(0.0, 0.28, 0.08), _shade(0.68), 0.04, Vector3(-0.08, 0.0, 0.0))
	_b_bevel(head, Vector3(0.34, 0.12, 0.12), Vector3(0.0, 0.08, 0.27), _shade(0.60), 0.03)
	for side in [-1.0, 1.0]:
		_b_bevel(head, Vector3(0.10, 0.24, 0.28), Vector3(0.25 * side, 0.14, 0.04), _shade(0.58), 0.03)
		_b_bevel(head, Vector3(0.14, 0.10, 0.12), Vector3(0.16 * side, 0.32, -0.04), _shade(0.90), 0.02, Vector3(0.0, 0.0, 0.4 * side))
	_b_bevel(head, Vector3(0.22, 0.10, 0.20), Vector3(0.0, 0.32, 0.02), _shade(0.72), 0.03)
	_b_bevel(head, Vector3(0.18, 0.05, 0.22), Vector3(0.08, 0.33, -0.16), MOSS_BRIGHT, 0.02)
	for side in [-1.0, 1.0]:
		_b_sphere(head_glow, 0.052, Vector3(0.10 * side, 0.17, 0.26), GLOW_CORE, 8)
	_b_box(head_glow, Vector3(0.04, 0.06, 0.03), Vector3(0.0, 0.25, 0.30), GLOW_CYAN)

	# --- руки: массивные предплечья и кулаки, тёмные суставы и рунные трещины.
	for side in [-1.0, 1.0]:
		var arm: Array = arm_l if side < 0.0 else arm_r
		_b_sphere(arm, 0.25, Vector3.ZERO, JOINT, 8)
		_b_cyl(arm, 0.20, 0.25, 0.44, Vector3(0.0, -0.26, 0.01), _shade(0.74), Vector3.ZERO, 12)
		_b_bevel(arm, Vector3(0.42, 0.34, 0.54), Vector3(0.12 * side, -0.24, 0.0), _shade(0.88), 0.06)
		_b_sphere(arm, 0.21, Vector3(0.0, -0.52, 0.02), JOINT, 8)
		_b_cyl(arm, 0.28, 0.28, 0.10, Vector3(0.0, -0.54, 0.02), JOINT, Vector3.ZERO, 12)
		_b_bevel(arm, Vector3(0.50, 0.56, 0.58), Vector3(0.0, -0.80, 0.03), _shade(0.80), 0.09)
		_b_bevel(arm, Vector3(0.42, 0.40, 0.16), Vector3(0.0, -0.78, 0.32), _shade(1.0), 0.05)
		_b_cyl(arm, 0.24, 0.24, 0.12, Vector3(0.0, -1.08, 0.03), JOINT, Vector3.ZERO, 12)
		_b_bevel(arm, Vector3(0.64, 0.52, 0.62), Vector3(0.0, -1.32, 0.05), _shade(0.68), 0.09)
		for i in 4:
			_b_bevel(arm, Vector3(0.14, 0.16, 0.14), Vector3(-0.24 + 0.16 * float(i), -1.26, 0.36), _shade(0.96), 0.03)
		_b_bevel(arm, Vector3(0.22, 0.26, 0.34), Vector3(-0.34 * side, -1.32, 0.12), _shade(0.74), 0.04)
		_b_bevel(arm, Vector3(0.18, 0.20, 0.16), Vector3(0.20 * side, -0.86, 0.10), MOSS_BRIGHT, 0.02)

	# --- ядро в груди: каменное гнездо, камни-лепестки, эмиссивная сфера.
	_b_cyl(stone, 0.30, 0.30, 0.14, Vector3(0.0, 2.02, 0.53), _shade(0.68), Vector3(PI * 0.5, 0.0, 0.0), 12)
	for i in 4:
		var a := TAU * float(i) / 4.0 + PI * 0.25
		_b_bevel(stone, Vector3(0.18, 0.18, 0.20), Vector3(cos(a) * 0.30, 2.02 + sin(a) * 0.30, 0.53), _shade(0.90), 0.03, Vector3(0.0, 0.0, a))
	_b_sphere(glow, 0.17, Vector3(0.0, 2.02, 0.54), GLOW_CYAN, 10)
	_b_sphere(glow, 0.10, Vector3(0.0, 2.02, 0.60), Color(0.96, 1.0, 1.0), 8)

	# --- трещины по корпусу: холодный циан, отдельный unshaded-меш.
	_b_seg(glow, Vector3(0.18, 1.62, 0.50), Vector3(0.08, 1.82, 0.51), 0.035, GLOW_CYAN)
	_b_seg(glow, Vector3(0.24, 2.28, 0.50), Vector3(0.10, 2.14, 0.56), 0.03, GLOW_CYAN)
	_b_seg(glow, Vector3(-0.22, 2.26, 0.48), Vector3(-0.30, 2.08, 0.52), 0.028, GLOW_CYAN)
	_b_seg(glow, Vector3(-0.28, 1.46, 0.44), Vector3(-0.12, 1.30, 0.46), 0.03, GLOW_CYAN)
	_b_seg(glow, Vector3(0.30, 1.30, 0.44), Vector3(0.16, 1.18, 0.42), 0.025, GLOW_CYAN)
	_b_seg(glow, Vector3(0.0, 2.74, 0.02), Vector3(0.0, 2.62, 0.06), 0.026, GLOW_CYAN)
	for side in [-1.0, 1.0]:
		_b_seg(glow, Vector3(0.92 * side, 2.66, -0.12), Vector3(1.14 * side, 2.66, 0.12), 0.03, GLOW_CYAN)
		_b_seg(glow, Vector3(1.14 * side, 2.66, 0.12), Vector3(1.22 * side, 2.60, 0.30), 0.022, GLOW_CYAN)
		_b_seg(glow, Vector3(1.30 * side, 2.22, -0.38), Vector3(1.24 * side, 2.10, -0.44), 0.022, GLOW_CYAN)

	# Руны на правом предплечье и кулаке — двигаются вместе с ArmR.
	_b_seg(arm_r_glow, Vector3(0.02, -0.68, 0.30), Vector3(0.06, -0.90, 0.30), 0.03, GLOW_CYAN)
	_b_seg(arm_r_glow, Vector3(0.06, -0.90, 0.30), Vector3(-0.04, -1.08, 0.30), 0.026, GLOW_CYAN)
	_b_seg(arm_r_glow, Vector3(-0.16, -1.28, 0.36), Vector3(0.10, -1.24, 0.36), 0.026, GLOW_CYAN)
	_b_sphere(arm_r_glow, 0.05, Vector3(0.0, -0.60, 0.32), GLOW_CYAN, 7)
	_b_sphere(arm_r_glow, 0.045, Vector3(0.02, -1.30, 0.38), GLOW_CORE, 7)


# ---------------------------------------------------------------- башня

static func build_tower(visual_root: Node3D, body_color: Color) -> void:
	if visual_root == null:
		return
	if not _tower_cache.has("body"):
		var body := _batch()
		# --- ступенчатое основание с четырьмя контрфорсами.
		_b_cyl(body, 1.34, 1.44, 0.26, Vector3(0.0, 0.13, 0.0), _shade(0.34), Vector3.ZERO, 8)
		_b_cyl(body, 1.12, 1.24, 0.20, Vector3(0.0, 0.36, 0.0), _shade(0.48), Vector3.ZERO, 8)
		_b_bevel(body, Vector3(1.66, 0.16, 1.66), Vector3(0.0, 0.54, 0.0), _shade(0.60), 0.05)
		for i in 4:
			var a := TAU * float(i) / 4.0 + PI * 0.25
			var px := sin(a) * 0.60
			var pz := cos(a) * 0.60
			_b_bevel(body, Vector3(0.34, 0.44, 0.30), Vector3(px, 0.34, pz),
				_shade(0.66), 0.05, Vector3(0.0, a, 0.0))
			_b_box(body, Vector3(0.38, 0.10, 0.34), Vector3(px, 0.60, pz),
				_shade(0.88), Vector3(0.0, a, 0.0))
			# Мох у подножия.
			_b_box(body, Vector3(0.22, 0.09, 0.16), Vector3(px * 1.10, 0.62, pz * 1.10), MOSS,
				Vector3(0.0, a, 0.0))
		# --- гранёный ствол: шестигранник, четыре пилястра, три пояса.
		_b_cyl(body, 0.56, 0.78, 1.90, Vector3(0.0, 1.56, 0.0), _shade(0.84), Vector3.ZERO, 6)
		for i in 4:
			var a := TAU * float(i) / 4.0
			var px := sin(a) * 0.64
			var pz := cos(a) * 0.64
			_b_bevel(body, Vector3(0.24, 1.44, 0.18), Vector3(px, 1.52, pz),
				_shade(0.70), 0.04, Vector3(0.0, a + PI * 0.5, 0.0))
		for y in [1.10, 1.58, 2.06]:
			_b_cyl(body, 0.70, 0.70, 0.08, Vector3(0.0, y, 0.0), _shade(0.58), Vector3.ZERO, 6)
		# Резные руны на южной грани (камера смотрит с +Z).
		for i in 3:
			_b_box(body, Vector3(0.05, 0.22, 0.02), Vector3(-0.14 + 0.14 * float(i), 1.52, 0.70),
				_shade(0.30))
		# --- капитель: раструб, карниз, четыре зубца.
		_b_cyl(body, 0.96, 0.62, 0.26, Vector3(0.0, 2.44, 0.0), _shade(0.72), Vector3.ZERO, 6)
		_b_cyl(body, 0.98, 0.98, 0.12, Vector3(0.0, 2.63, 0.0), _shade(0.90), Vector3.ZERO, 8)
		for i in 4:
			var a := TAU * float(i) / 4.0 + PI * 0.25
			var px := sin(a) * 0.72
			var pz := cos(a) * 0.72
			_b_bevel(body, Vector3(0.30, 0.26, 0.28), Vector3(px, 2.82, pz),
				_shade(0.82), 0.04, Vector3(0.0, a, 0.0))
			_b_box(body, Vector3(0.34, 0.07, 0.32), Vector3(px, 2.96, pz),
				_shade(0.96), Vector3(0.0, a, 0.0))
		_tower_cache["body"] = _commit(body)
	if not _tower_cache.has("crystal"):
		var crystal := _batch()
		# Огранённый кристалл: две шестигранные пирамиды и поясок.
		_b_cone(crystal, 0.355, 0.500, Vector3(0.0, 0.330, 0.0), Color(1.0, 1.0, 1.0), Vector3.ZERO, 6)
		_b_cone(crystal, 0.355, 0.460, Vector3(0.0, -0.260, 0.0), Color(0.88, 0.88, 0.94),
			Vector3(PI, 0.0, 0.0), 6)
		_b_cyl(crystal, 0.360, 0.360, 0.180, Vector3(0.0, 0.0, 0.0), Color(0.78, 0.78, 0.86),
			Vector3.ZERO, 6)
		_tower_cache["crystal"] = _commit(crystal)
	if not _tower_cache.has("orbit"):
		var orbit := _batch()
		# Два кольца вокруг кристалла + три осколка.
		_add_mesh(orbit, _ring_mesh(0.800, 0.030, 12, 4), _tf(Vector3.ZERO), Color.WHITE)
		_add_mesh(orbit, _ring_mesh(0.580, 0.022, 10, 4),
			_tf(Vector3(0.0, 0.300, 0.0), Vector3(0.55, 0.0, 0.22)), Color.WHITE)
		for i in 3:
			var angle := TAU * float(i) / 3.0
			_b_box(orbit, Vector3(0.150, 0.110, 0.150),
				Vector3(cos(angle) * 0.800, 0.0, sin(angle) * 0.800), Color.WHITE,
				Vector3(0.0, angle, 0.0))
		_tower_cache["orbit"] = _commit(orbit)

	var root := Node3D.new()
	root.name = "Silhouette"
	visual_root.add_child(root)
	_mesh_node(root, "Body", _tower_cache["body"], Vector3.ZERO, _tower_stone_material(body_color))

	var crystal_pivot := _pivot(root, "CrystalPivot", Vector3(0.0, 3.1, 0.0))
	_mesh_node(crystal_pivot, "Crystal", _tower_cache["crystal"], Vector3.ZERO, glow_material(body_color.lightened(0.45)), false)

	var orbit := _pivot(root, "Orbit", Vector3(0.0, 3.14, 0.0))
	_mesh_node(orbit, "OrbitMesh", _tower_cache["orbit"], Vector3.ZERO, glow_material(body_color.darkened(0.05)), false)
