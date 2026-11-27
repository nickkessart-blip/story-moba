class_name BBModel
extends RefCounted
## Минимальный загрузчик .bbmodel (Blockbench, format 5.0) для статических
## кубических моделей: кубы, группы, UV и встроенные PNG-текстуры.
## Не заменяет Blockbench-анимации — для них позже отдельный путь через glTF.

static var _cache: Dictionary = {}


static func load_model(path: String, scale := 1.0) -> Node3D:
	var mesh: ArrayMesh = _cache.get(path) as ArrayMesh
	if mesh == null:
		var text := FileAccess.get_file_as_string(path)
		if text.is_empty():
			return null
		var data = JSON.parse_string(text)
		if not (data is Dictionary):
			return null
		mesh = _build_mesh(data)
		if mesh == null:
			return null
		_cache[path] = mesh
	var root := Node3D.new()
	root.name = "BBModel"
	var mi := MeshInstance3D.new()
	mi.name = "Mesh"
	mi.mesh = mesh
	mi.set_meta("keep_mat", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * scale
	root.add_child(mi)
	return root


static func _build_mesh(data: Dictionary) -> ArrayMesh:
	var elements: Array = data.get("elements", [])
	var meshes: Array = data.get("meshes", [])
	if elements.is_empty() and meshes.is_empty():
		return null
	var resolution: Dictionary = data.get("resolution", {"width": 128, "height": 128})
	var rw := maxf(float(resolution.get("width", 128)), 1.0)
	var rh := maxf(float(resolution.get("height", 128)), 1.0)

	var textures: Array = data.get("textures", [])
	var tex_map := {}
	for i in textures.size():
		var tex: Dictionary = textures[i] if textures[i] is Dictionary else {}
		var uuid := str(tex.get("uuid", ""))
		if uuid != "":
			tex_map[uuid] = i

	var by_id := {}
	for e in elements:
		if e is Dictionary:
			by_id[str(e.get("uuid", ""))] = e
	for m in meshes:
		if m is Dictionary:
			by_id[str(m.get("uuid", ""))] = m

	var batches: Dictionary = {}
	var outliner: Array = data.get("outliner", [])
	var ctx := {
		"uv": Vector2(rw, rh),
		"map": tex_map,
	}
	if outliner.is_empty():
		for e in elements:
			if e is Dictionary:
				_add_node(e, Transform3D(), batches, ctx)
		for m in meshes:
			if m is Dictionary:
				_add_node(m, Transform3D(), batches, ctx)
	else:
		for item in outliner:
			_walk_outliner(item, Transform3D(), by_id, batches, ctx)

	var mesh := ArrayMesh.new()
	# Текстуры декодируем только для тех индексов, которые реально попали в батчи:
	# в моделях часто остаются неиспользованные варианты, и их PNG — самая
	# дорогая часть загрузки.
	for tex_key in batches.keys():
		var st: SurfaceTool = batches[tex_key]
		st.commit(mesh)
		var surface := mesh.get_surface_count() - 1
		var idx := int(tex_key)
		var mat: Material
		if idx >= 0 and idx < textures.size():
			mat = _texture_material(textures[idx] if textures[idx] is Dictionary else {})
		else:
			mat = Cel.material("paint", Color.WHITE, 0.3)
		mesh.surface_set_material(surface, mat)
	if mesh.get_surface_count() == 0:
		return null
	return mesh


static func _walk_outliner(item, parent_xform: Transform3D, by_id: Dictionary, batches: Dictionary, ctx: Dictionary) -> void:
	if item is String:
		var e = by_id.get(item, null)
		if e is Dictionary:
			_add_node(e, parent_xform, batches, ctx)
		return
	if not (item is Dictionary):
		return
	var origin := _vec(item.get("origin", [0, 0, 0]))
	var rot := _angles(item.get("rotation", [0, 0, 0]))
	var xform := parent_xform * _around(origin, rot)
	for child in item.get("children", []):
		_walk_outliner(child, xform, by_id, batches, ctx)


static func _add_node(e: Dictionary, parent_xform: Transform3D, batches: Dictionary, ctx: Dictionary) -> void:
	if e.has("vertices") and e.has("faces"):
		_add_mesh(e, parent_xform, batches, ctx)
	else:
		_add_cube(e, parent_xform, batches, ctx)


static func _batch_for(batches: Dictionary, tex_idx: int) -> SurfaceTool:
	if not batches.has(tex_idx):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[tex_idx] = st
	return batches[tex_idx]


## UV в мешах Blockbench заданы в единицах разрешения проекта (0..resolution),
## но встречаются и нормализованные 0..1. Определяем по максимуму.
static func _mesh_uv_scale(uv_map: Dictionary, _tex_idx: int, ctx: Dictionary) -> Vector2:
	var largest := 1.001
	for k in uv_map.keys():
		var uv = uv_map[k]
		if uv is Array and uv.size() >= 2:
			largest = maxf(largest, maxf(absf(float(uv[0])), absf(float(uv[1]))))
	if largest <= 1.5:
		return Vector2.ONE
	return ctx.get("uv", Vector2(128.0, 128.0))


static func _add_mesh(e: Dictionary, parent_xform: Transform3D, batches: Dictionary, ctx: Dictionary) -> void:
	var origin := _vec(e.get("origin", [0, 0, 0]))
	var rot := _angles(e.get("rotation", [0, 0, 0]))
	var xform := parent_xform * Transform3D(Basis.from_euler(rot, EULER_ORDER_ZYX), origin)
	var verts: Dictionary = e.get("vertices", {})
	var faces: Dictionary = e.get("faces", {})
	# Blockbench хранит меши с обходом против часовой (CCW, положительный объём),
	# а Godot считает лицевыми грани по часовой. Поэтому наружу отдаём CW, а
	# нормаль всегда берём наружную — независимо от исходного обхода.
	var ccw := _mesh_is_ccw(verts, faces)
	for face_key in faces.keys():
		var face = faces[face_key]
		if not (face is Dictionary):
			continue
		var keys = face.get("vertices", [])
		if not (keys is Array) or keys.size() < 3:
			continue
		var tex = face.get("texture", e.get("texture", -1))
		if tex == null:
			continue
		var tex_idx := _texture_index(tex, ctx)
		var st := _batch_for(batches, tex_idx)
		var uv_map = face.get("uv", {})
		var uv_scale := _mesh_uv_scale(uv_map if uv_map is Dictionary else {}, tex_idx, ctx)
		var pts: Array = []
		for k in keys:
			if verts.has(k):
				pts.append((xform * _vec(verts[k])) / 16.0)
		if pts.size() < 3:
			continue
		for i in range(1, pts.size() - 1):
			var p0: Vector3 = pts[0]
			var p1: Vector3 = pts[i]
			var p2: Vector3 = pts[i + 1]
			var n_raw := (p1 - p0).cross(p2 - p0)
			if n_raw.length_squared() < 1e-12:
				continue
			var outward := n_raw.normalized()
			if not ccw:
				outward = -outward
			var order_keys: Array
			var order_pts: Array
			if ccw:
				# Разворачиваем в CW и сохраняем наружную нормаль.
				order_keys = [keys[0], keys[i + 1], keys[i]]
				order_pts = [p0, p2, p1]
			else:
				order_keys = [keys[0], keys[i], keys[i + 1]]
				order_pts = [p0, p1, p2]
			var uvs: Array = []
			for k in order_keys:
				if uv_map is Dictionary and uv_map.has(k):
					var uv: Array = uv_map[k]
					uvs.append(Vector2(float(uv[0]), float(uv[1])) / uv_scale)
				else:
					uvs.append(Vector2.ZERO)
			for j in 3:
				st.set_normal(outward)
				st.set_uv(uvs[j])
				st.add_vertex(order_pts[j])


## true, если обход меша CCW-наружу. Для замкнутых мешей решает знак объёма,
## для плоских — голосование «наружу от центра».
static func _mesh_is_ccw(verts: Dictionary, faces: Dictionary) -> bool:
	if verts.is_empty() or faces.is_empty():
		return true
	var volume := 0.0
	var centroid := Vector3.ZERO
	for k in verts.keys():
		centroid += _vec(verts[k])
	centroid /= float(maxi(verts.size(), 1))
	for face_key in faces.keys():
		var face = faces[face_key]
		if not (face is Dictionary):
			continue
		var keys = face.get("vertices", [])
		if not (keys is Array) or keys.size() < 3:
			continue
		var ps: Array = []
		var valid := true
		for k in keys:
			if not verts.has(k):
				valid = false
				break
			ps.append(_vec(verts[k]))
		if not valid:
			continue
		for i in range(1, ps.size() - 1):
			var p0: Vector3 = ps[0]
			var p1: Vector3 = ps[i]
			var p2: Vector3 = ps[i + 1]
			volume += p0.dot(p1.cross(p2)) / 6.0
	if absf(volume) > 1e-5:
		return volume > 0.0
	# Плоский/открытый меш: голосование по направлению от центра.
	var outward := 0
	var inward := 0
	for face_key in faces.keys():
		var face = faces[face_key]
		if not (face is Dictionary):
			continue
		var keys = face.get("vertices", [])
		if not (keys is Array) or keys.size() < 3:
			continue
		if not (verts.has(keys[0]) and verts.has(keys[1]) and verts.has(keys[2])):
			continue
		var p0 := _vec(verts[keys[0]])
		var p1 := _vec(verts[keys[1]])
		var p2 := _vec(verts[keys[2]])
		var normal := (p1 - p0).cross(p2 - p0)
		var center := (p0 + p1 + p2) / 3.0
		if normal.dot(center - centroid) >= 0.0:
			outward += 1
		else:
			inward += 1
	return outward >= inward



static func _add_cube(e: Dictionary, parent_xform: Transform3D, batches: Dictionary, ctx: Dictionary) -> void:
	var from := _vec(e.get("from", [0, 0, 0]))
	var to := _vec(e.get("to", [0, 0, 0]))
	var origin := _vec(e.get("origin", (from + to) * 0.5))
	var rot := _angles(e.get("rotation", [0, 0, 0]))
	var xform := parent_xform * _around(origin, rot)
	var faces: Dictionary = e.get("faces", {})
	var uv_size: Vector2 = ctx.get("uv", Vector2(128.0, 128.0))
	var lo := Vector3(minf(from.x, to.x), minf(from.y, to.y), minf(from.z, to.z))
	var hi := Vector3(maxf(from.x, to.x), maxf(from.y, to.y), maxf(from.z, to.z))
	for face_name in ["east", "west", "up", "down", "south", "north"]:
		var face = faces.get(face_name, null)
		if not (face is Dictionary):
			continue
		var uv = face.get("uv", null)
		if not (uv is Array) or uv.size() < 4:
			continue
		var tex = face.get("texture", -1)
		if tex == null:
			continue
		var tex_idx := _texture_index(tex, ctx)
		var st := _batch_for(batches, tex_idx)
		var corners := _face_corners(face_name, lo, hi)
		var normal := _face_normal(face_name)
		var u1 := float(uv[0])
		var v1 := float(uv[1])
		var u2 := float(uv[2])
		var v2 := float(uv[3])
		var uvs := [Vector2(u1, v1), Vector2(u1, v2), Vector2(u2, v2), Vector2(u2, v1)]
		var order := [0, 1, 2, 0, 2, 3]
		for k in order:
			var p: Vector3 = (xform * corners[k]) / 16.0
			st.set_normal(xform.basis * normal)
			st.set_uv(uvs[k] / uv_size)
			st.add_vertex(p)


static func _texture_index(tex, ctx: Dictionary) -> int:
	if typeof(tex) == TYPE_FLOAT or typeof(tex) == TYPE_INT:
		return int(tex)
	var map: Dictionary = ctx.get("map", {})
	if map.has(str(tex)):
		return int(map[str(tex)])
	return -1


static func _texture_material(tex: Dictionary) -> Material:
	var source := str(tex.get("source", ""))
	if source.begins_with("data:image"):
		var comma := source.find(",")
		if comma > 0:
			var raw := Marshalls.base64_to_raw(source.substr(comma + 1))
			var img := Image.new()
			if img.load_png_from_buffer(raw) == OK:
				var emissive := 1.0 if str(tex.get("render_mode", "default")) == "emissive" else 0.0
				return Cel.textured(ImageTexture.create_from_image(img), Color.WHITE, 1.0, false, emissive)
	return Cel.material("paint", Color.WHITE, 0.3, 0.6, false, 3.0, 0.12)


static func _face_corners(face: String, lo: Vector3, hi: Vector3) -> Array:
	match face:
		"east":
			return [Vector3(hi.x, lo.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(hi.x, lo.y, hi.z)]
		"west":
			return [Vector3(lo.x, lo.y, hi.z), Vector3(lo.x, hi.y, hi.z), Vector3(lo.x, hi.y, lo.z), Vector3(lo.x, lo.y, lo.z)]
		"up":
			return [Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
		"down":
			return [Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z)]
		"south":
			return [Vector3(lo.x, lo.y, hi.z), Vector3(hi.x, lo.y, hi.z), Vector3(hi.x, hi.y, hi.z), Vector3(lo.x, hi.y, hi.z)]
		_:
			return [Vector3(hi.x, lo.y, lo.z), Vector3(lo.x, lo.y, lo.z), Vector3(lo.x, hi.y, lo.z), Vector3(hi.x, hi.y, lo.z)]


static func _face_normal(face: String) -> Vector3:
	match face:
		"east":
			return Vector3.RIGHT
		"west":
			return Vector3.LEFT
		"up":
			return Vector3.UP
		"down":
			return Vector3.DOWN
		"south":
			return Vector3.BACK
		_:
			return Vector3.FORWARD


static func _vec(a) -> Vector3:
	if a is Array and a.size() >= 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func _angles(a) -> Vector3:
	var v := _vec(a)
	return Vector3(deg_to_rad(v.x), deg_to_rad(v.y), deg_to_rad(v.z))


static func _around(origin: Vector3, angles: Vector3) -> Transform3D:
	var b := Basis.from_euler(angles, EULER_ORDER_ZYX)
	return Transform3D(Basis(), origin) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis(), -origin)
