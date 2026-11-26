class_name Fx
extends RefCounted
## Эффекты и общие меши. Всё кэшируется: создание TorusMesh/Material
## в бою даёт фриз на компиляции шейдера, поэтому первый экземпляр
## прогревается на старте (main._warmup).
##
## Стиль каменного голема: кольца — два вложенных «мазка» с разрывами и
## неровной толщиной, попадания — handpainted-вспышка + каменные осколки,
## пепел — тёплый камень. Unshaded, vertex color, без шейдерных декалей
## (GL Compatibility), один меш = одна поверхность = один draw call.

## Тёплый камень для осколков и пепла: холодные тени, тёплый ключевой свет.
const STONE_WARM := Color(0.50, 0.42, 0.34)
const STONE_ASH := Color(0.44, 0.38, 0.32)
const HIT_WARM := Color(1.0, 0.86, 0.52)

static var _torus_cache: Dictionary = {}
static var _decal_meshes: Dictionary = {}
static var _decal_mat: StandardMaterial3D
static var _flash_mat: StandardMaterial3D
static var _particle_mesh: QuadMesh
static var _particle_mats: Dictionary = {}
static var _fade_gradient: Gradient

static var _ring_mesh: ArrayMesh
static var _flash_mesh: ArrayMesh
static var _flash_mat_template: StandardMaterial3D
static var _shard_mesh: PrismMesh
static var _shard_mats: Dictionary = {}
static var _orb_meshes: Dictionary = {}
static var _orb_mats: Dictionary = {}
static var _halo_mats: Dictionary = {}


static func torus_mesh(radius: float) -> TorusMesh:
	var key := "%.2f" % radius
	if _torus_cache.has(key):
		return _torus_cache[key]
	var m := TorusMesh.new()
	m.outer_radius = radius
	m.inner_radius = maxf(radius - maxf(radius * 0.045, 0.03), radius * 0.8)
	m.rings = 48
	m.ring_segments = 4
	_torus_cache[key] = m
	return m


static func ring_material(color: Color, use_vertex_color := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = use_vertex_color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


## Постоянное кольцо: единичный «нарисованный» меш, растянутый до нужного радиуса.
static func ring_node(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _ring_mesh_res()
	mi.material_override = ring_material(color, true)
	mi.scale = Vector3(radius, 0.03, radius)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Разовое расширяющееся кольцо с затуханием.
static func ring(parent: Node, point: Vector3, radius: float, color: Color, duration := 0.35) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mi := ring_node(radius, Color(color.r, color.g, color.b, 0.6))
	parent.add_child(mi)
	if parent is Node3D:
		mi.global_position = point + Vector3(0.0, 0.03, 0.0)
	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius * 1.28, 0.03, radius * 1.28), duration)
	tw.tween_property(mi, "rotation:y", 0.35, duration)
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


## Короткая вспышка попадания: билборд-«мазок» + малое кольцо по земле.
static func flash(parent: Node, point: Vector3, color: Color) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var mi := MeshInstance3D.new()
	mi.name = "HitFlash"
	mi.mesh = _flash_mesh_res()
	var mat := _flash_mat_res().duplicate() as StandardMaterial3D
	mat.albedo_color = Color(color.r, color.g, color.b, 0.9)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * 0.8
	parent.add_child(mi)
	if parent is Node3D:
		mi.global_position = point
	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * 1.15, 0.18)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.18)
	tw.chain().tween_callback(mi.queue_free)
	ring(parent, point, 0.55, color, 0.2)


## Вспышка попадания + искры + пара каменных осколков. Только для заметных ударов.
static func hit_flash(parent: Node, point: Vector3, color: Color) -> void:
	flash(parent, point, color)
	spark_burst(parent, point, Color(color.r, color.g, color.b, 1.0), 4, 3.0)
	_chunk_burst(parent, point, _stone_tint(color, 0.45), 2, 0.7, 0.55, 0.38)


## Ударное кольцо босса/рывка.
static func impact_ring(parent: Node, point: Vector3, radius: float, color: Color, duration := 0.32) -> void:
	ring(parent, point, radius, color, duration)
	spark_burst(parent, point + Vector3(0.0, 0.2, 0.0), color, 8, 4.5)
	_chunk_burst(parent, point, _stone_tint(color, 0.4), 3, 1.4, 0.9, 0.45)


# ---------------------------------------------------------------- геометрия колец

## Один меш на все кольца: тонкая сплошная кромка + толстая дуга с разрывами
## + короткие внешние «мазки». Вершинный цвет несёт толщину/альфу, поэтому
## кольцо остаётся одной поверхностью = один draw call.
static func _ring_mesh_res() -> ArrayMesh:
	if _ring_mesh != null:
		return _ring_mesh
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_band(verts, normals, colors, indices, 0.952, 1.0, 56, 1.0)
	var gap := 0.13
	var arc := TAU / 3.0 - gap
	for k in 3:
		_band(verts, normals, colors, indices, 0.70, 0.86, 12, 0.62,
			TAU * float(k) / 3.0 + gap * 0.5, arc)
	for k in 6:
		_band(verts, normals, colors, indices, 1.02, 1.055, 2, 0.45,
			TAU * float(k) / 6.0 + 0.09, 0.22)
	var m := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_ring_mesh = m
	return m


## Полоса кольца: квады между r_in и r_out с лёгким дрожанием кромки,
## «кистевой» пульсацией альфы и сдвигом по y (чтобы не спорить с землёй).
static func _band(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	indices: PackedInt32Array,
	r_in: float,
	r_out: float,
	segments: int,
	alpha: float,
	start: float = 0.0,
	arc: float = TAU,
	y: float = 0.0,
	tint: Color = Color.WHITE
) -> void:
	var base := verts.size()
	var segs := maxi(segments, 2)
	for i in segs + 1:
		var t := float(i) / float(segs)
		var a := start + arc * t
		var wob := 0.010 * sin(a * 5.0 + 1.7)
		var shade := 0.86 + 0.14 * sin(a * 3.0 + 0.6)
		var c := Color(tint.r, tint.g, tint.b, clampf(alpha * tint.a * shade, 0.0, 1.0))
		verts.append(Vector3(cos(a) * r_in, y, sin(a) * r_in))
		normals.append(Vector3.UP)
		colors.append(c)
		verts.append(Vector3(cos(a) * (r_out + wob), y, sin(a) * (r_out + wob)))
		normals.append(Vector3.UP)
		colors.append(c)
	for i in segs:
		var v := base + i * 2
		indices.append(v)
		indices.append(v + 2)
		indices.append(v + 1)
		indices.append(v + 1)
		indices.append(v + 2)
		indices.append(v + 3)


# ---------------------------------------------------------------- декаль под юнитом

## Один меш на команду: тёмный диск + цветное кольцо с разрывами.
## Одна поверхность = один draw call, материал и геометрия общие.
static func ground_decal_node(team: int) -> MeshInstance3D:
	if not _decal_meshes.has(team):
		_decal_meshes[team] = _build_decal(team)
	if _decal_mat == null:
		_decal_mat = StandardMaterial3D.new()
		_decal_mat.albedo_color = Color.WHITE
		_decal_mat.vertex_color_use_as_albedo = true
		_decal_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_decal_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_decal_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "GroundDecal"
	mi.mesh = _decal_meshes[team]
	mi.material_override = _decal_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build_decal(team: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 20
	disc.rings = 1
	_append_geo(verts, normals, colors, indices, disc, Transform3D.IDENTITY, Color(0.14, 0.13, 0.12, 0.32))

	# Светлая «подкладка» — как подмалёвок под кольцом.
	var inner := CylinderMesh.new()
	inner.top_radius = 0.74
	inner.bottom_radius = 0.74
	inner.height = 0.021
	inner.radial_segments = 16
	inner.rings = 1
	_append_geo(verts, normals, colors, indices, inner,
		Transform3D(Basis.IDENTITY, Vector3(0.0, 0.002, 0.0)), Color(0.30, 0.27, 0.23, 0.14))

	var ring_color := Color(0.46, 0.70, 1.0, 0.66) if team == 0 else Color(1.0, 0.47, 0.30, 0.66)
	var gap := 0.11
	for k in 3:
		_band(verts, normals, colors, indices, 1.27, 1.40, 12, 1.0,
			TAU * float(k) / 3.0 + gap * 0.5, TAU / 3.0 - gap, 0.012, ring_color)
	_band(verts, normals, colors, indices, 1.10, 1.135, 40, 0.42,
		0.0, TAU, 0.012, ring_color.darkened(0.35))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m


static func _append_geo(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	indices: PackedInt32Array,
	mesh: Mesh,
	xform: Transform3D,
	color: Color
) -> void:
	var arrays := mesh.surface_get_arrays(0)
	var src_v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var src_n = arrays[Mesh.ARRAY_NORMAL]
	var src_i = arrays[Mesh.ARRAY_INDEX]
	var base := verts.size()
	var nb := xform.basis.inverse().transposed()
	var has_normals: bool = src_n != null and src_n.size() == src_v.size()
	for i in src_v.size():
		verts.append(xform * src_v[i])
		normals.append((nb * src_n[i]).normalized() if has_normals else Vector3.UP)
		colors.append(color)
	if src_i == null or src_i.is_empty():
		for i in src_v.size():
			indices.append(base + i)
	else:
		for i in src_i.size():
			indices.append(base + int(src_i[i]))


# ---------------------------------------------------------------- вспышка модели

## Общий материал для material_overlay: короткая белая вспышка без копий материалов.
static func flash_overlay() -> StandardMaterial3D:
	if _flash_mat != null:
		return _flash_mat
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.8, 0.92, 1.0, 0.32)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flash_mat = m
	return m


# ---------------------------------------------------------------- вспышка удара

## Билборд-«мазок»: два зубчатых веера с прозрачными кончиками.
## Одна поверхность, альфа в вершинном цвете — дешёвый painterly-поп.
static func _flash_mesh_res() -> ArrayMesh:
	if _flash_mesh != null:
		return _flash_mesh
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_star(verts, normals, colors, indices, 0.52, 0.17, 11, 0.9, 0.0)
	_star(verts, normals, colors, indices, 0.34, 0.13, 9, 0.55, 0.28)
	var m := ArrayMesh.new()
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_flash_mesh = m
	return m


static func _star(
	verts: PackedVector3Array,
	normals: PackedVector3Array,
	colors: PackedColorArray,
	indices: PackedInt32Array,
	r_tip: float,
	r_valley: float,
	spokes: int,
	core_alpha: float,
	phase: float
) -> void:
	var base := verts.size()
	verts.append(Vector3.ZERO)
	normals.append(Vector3(0.0, 0.0, 1.0))
	colors.append(Color(core_alpha, core_alpha, core_alpha, core_alpha))
	var count := spokes * 2
	for i in count:
		var a := phase + TAU * float(i) / float(count)
		var tip := (i % 2) == 0
		var r := r_tip if tip else r_valley
		if tip:
			r *= 0.86 + 0.14 * sin(a * 4.0 + 0.9)
		# Гасим и RGB, и альфу: с additive-блендом кончик не даёт вклада
		# даже если драйвер игнорирует вершинную альфу.
		var f := 0.0 if tip else core_alpha * 0.45
		verts.append(Vector3(cos(a) * r, sin(a) * r, 0.0))
		normals.append(Vector3(0.0, 0.0, 1.0))
		colors.append(Color(f, f, f, f))
	for i in count:
		indices.append(base)
		indices.append(base + 1 + i)
		indices.append(base + 1 + (i + 1) % count)


static func _flash_mat_res() -> StandardMaterial3D:
	if _flash_mat_template != null:
		return _flash_mat_template
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 1.0, 1.0, 0.95)
	m.vertex_color_use_as_albedo = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	# Вспышка должна читаться поверх тела цели, а не тонуть в нём.
	m.no_depth_test = true
	_flash_mat_template = m
	return m


# ---------------------------------------------------------------- осколки камня

static func _stone_tint(color: Color, amount: float) -> Color:
	return color.lerp(STONE_WARM, clampf(amount, 0.0, 1.0)).lightened(0.08)


static func _shard_mesh_res() -> PrismMesh:
	if _shard_mesh != null:
		return _shard_mesh
	var m := PrismMesh.new()
	m.size = Vector3(0.17, 0.28, 0.15)
	_shard_mesh = m
	return m


static func _shard_material(tint: Color) -> ShaderMaterial:
	var key := tint.to_html()
	if _shard_mats.has(key):
		return _shard_mats[key]
	var m := Cel.material("stone", tint, 0.55, 1.1, false, 3.0, 0.22)
	_shard_mats[key] = m
	return m


## 1–4 короткоживущих осколка: всплеск вверх, вращение, сжатие в ноль.
static func _chunk_burst(
	parent: Node,
	point: Vector3,
	tint: Color,
	count: int,
	spread := 1.0,
	rise := 0.6,
	life := 0.45
) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var n := clampi(int(round(float(count) * Settings.particles)), 1, 4)
	var mat := _shard_material(tint)
	var shard := _shard_mesh_res()
	for i in n:
		var mi := MeshInstance3D.new()
		mi.name = "Shard"
		mi.mesh = shard
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang := randf() * TAU
		var start := point + Vector3(0.0, randf_range(0.0, 0.12), 0.0)
		var dir := Vector3(cos(ang), 0.0, sin(ang)) * spread * randf_range(0.35, 1.0)
		var target := start + dir + Vector3.UP * rise * randf_range(0.7, 1.25)
		var s := randf_range(0.7, 1.2)
		mi.scale = Vector3(s, s * randf_range(0.75, 1.3), s)
		mi.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
		parent.add_child(mi)
		if parent is Node3D:
			mi.global_position = start
		var spin := Vector3(randf_range(-6.0, 6.0), randf_range(-6.0, 6.0), randf_range(-6.0, 6.0))
		var tw := parent.create_tween()
		tw.set_parallel(true)
		tw.tween_property(mi, "global_position", target, life * 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(mi, "rotation", mi.rotation + spin * life, life)
		tw.tween_property(mi, "scale", Vector3.ZERO, life * 0.35).set_delay(life * 0.65)
		tw.chain().tween_callback(mi.queue_free)


# ---------------------------------------------------------------- снаряды

## Ядро снаряда: низкополигональная сфера с cel-материалом (общий кэш Cel).
static func orb_mesh(radius: float) -> SphereMesh:
	var key := "%.2f" % radius
	if _orb_meshes.has(key):
		return _orb_meshes[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 10
	m.rings = 4
	_orb_meshes[key] = m
	return m


static func orb_halo_mesh(radius: float) -> SphereMesh:
	var key := "h%.2f" % radius
	if _orb_meshes.has(key):
		return _orb_meshes[key]
	var m := SphereMesh.new()
	m.radius = radius * 1.9
	m.height = radius * 3.8
	m.radial_segments = 12
	m.rings = 6
	_orb_meshes[key] = m
	return m


## Материал ядра: paint-текстура по UV (не триплан), чтобы камень не «плыл»
## при полёте, 3 полосы + rim для cel-силуэта. Кэш общий на все снаряды.
static func orb_material(color: Color) -> ShaderMaterial:
	var key := color.to_html()
	if _orb_mats.has(key):
		return _orb_mats[key]
	var m := Cel.material("paint", color.lightened(0.30), 0.45, -1.0, false, 3.0, 0.30, false)
	_orb_mats[key] = m
	return m


## Ореол: прозрачная сфера чуть больше ядра, цвет команды/героя.
static func orb_halo_material(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if _halo_mats.has(key):
		return _halo_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, 0.22)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halo_mats[key] = m
	return m


# ---------------------------------------------------------------- частицы

static func _particle_mesh_res() -> QuadMesh:
	if _particle_mesh != null:
		return _particle_mesh
	var m := QuadMesh.new()
	m.size = Vector2(0.14, 0.14)
	_particle_mesh = m
	return m


static func _fade_ramp() -> Gradient:
	if _fade_gradient != null:
		return _fade_gradient
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 1.0, 1.0, 1.0))
	g.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	g.add_point(0.65, Color(1.0, 1.0, 1.0, 0.75))
	_fade_gradient = g
	return g


static func _particle_material(spark: bool) -> StandardMaterial3D:
	var key := "spark" if spark else "ash"
	if _particle_mats.has(key):
		return _particle_mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.WHITE
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if spark else BaseMaterial3D.BLEND_MODE_MIX
	if not spark:
		# Пепел — handpainted-клочок камня, а не ровный квадрат.
		m.albedo_texture = Cel.PAINT_TEX
	_particle_mats[key] = m
	return m


static func _spawn_particles(parent: Node, point: Vector3, color: Color, amount: int, speed: float, spark: bool) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var p := CPUParticles3D.new()
	p.amount = clampi(int(round(float(amount) * Settings.particles)), 2, 20)
	p.lifetime = 0.5 if spark else 0.65
	p.one_shot = true
	p.explosiveness = 1.0
	p.randomness = 0.4
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 75.0 if spark else 55.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0.0, -9.0, 0.0) if spark else Vector3(0.0, -1.6, 0.0)
	p.scale_amount_min = 0.5 if spark else 0.8
	p.scale_amount_max = 1.15 if spark else 1.6
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.18
	p.color = color
	p.color_ramp = _fade_ramp()
	p.mesh = _particle_mesh_res()
	p.material_override = _particle_material(spark)
	p.emitting = false
	parent.add_child(p)
	if parent is Node3D:
		p.global_position = point
	p.emitting = true
	p.finished.connect(p.queue_free)


## Всплеск пепла при растворении: тёплый камень + 2–3 крупных осколка.
static func ash_burst(parent: Node, point: Vector3, color: Color, amount := 12) -> void:
	var warm := color.lerp(STONE_ASH, 0.45).lightened(0.06)
	_spawn_particles(parent, point, warm, amount, 1.8, false)
	_chunk_burst(parent, point, warm.lerp(STONE_WARM, 0.35).lightened(0.12), 3, 0.9, 0.5, 0.5)


## Подъём искр (удар, крит, слэм).
static func spark_burst(parent: Node, point: Vector3, color: Color, amount := 8, speed := 4.0) -> void:
	_spawn_particles(parent, point, color, amount, speed, true)


static func clear_cache() -> void:
	_torus_cache.clear()
	_decal_meshes.clear()
	_decal_mat = null
	_flash_mat = null
	_particle_mesh = null
	_particle_mats.clear()
	_fade_gradient = null
	_ring_mesh = null
	_flash_mesh = null
	_flash_mat_template = null
	_shard_mesh = null
	_shard_mats.clear()
	_orb_meshes.clear()
	_orb_mats.clear()
	_halo_mats.clear()
