class_name Fx
extends RefCounted
## Эффекты и общие меши. Всё кэшируется: создание TorusMesh/Material
## в бою даёт фриз на компиляции шейдера, поэтому первый экземпляр
## прогревается на старте (main._warmup).

static var _torus_cache: Dictionary = {}
static var _decal_meshes: Dictionary = {}
static var _decal_mat: StandardMaterial3D
static var _flash_mat: StandardMaterial3D
static var _particle_mesh: QuadMesh
static var _particle_mats: Dictionary = {}
static var _fade_gradient: Gradient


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


static func ring_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


## Постоянное кольцо: единичный тор, растянутый до нужного радиуса.
static func ring_node(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = torus_mesh(1.0)
	mi.material_override = ring_material(color)
	mi.scale = Vector3(radius, 0.03, radius)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Разовое расширяющееся кольцо с затуханием.
static func ring(parent: Node, point: Vector3, radius: float, color: Color, duration := 0.35) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var mi := ring_node(radius, Color(color.r, color.g, color.b, 0.55))
	parent.add_child(mi)
	if parent is Node3D:
		mi.global_position = point + Vector3(0.0, 0.03, 0.0)
	var tw := parent.create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius * 1.18, 0.03, radius * 1.18), duration)
	tw.tween_property(mi.material_override, "albedo_color:a", 0.0, duration)
	tw.chain().tween_callback(mi.queue_free)


## Короткая вспышка попадания.
static func flash(parent: Node, point: Vector3, color: Color) -> void:
	ring(parent, point, 0.55, color, 0.16)


## Вспышка попадания + немного искр. Только для заметных ударов.
static func hit_flash(parent: Node, point: Vector3, color: Color) -> void:
	flash(parent, point, color)
	spark_burst(parent, point, color, 4, 3.0)


## Ударное кольцо босса/рывка.
static func impact_ring(parent: Node, point: Vector3, radius: float, color: Color, duration := 0.32) -> void:
	ring(parent, point, radius, color, duration)
	spark_burst(parent, point + Vector3(0.0, 0.2, 0.0), color, 8, 4.5)


# ---------------------------------------------------------------- декаль под юнитом

## Один меш на команду: тёмный диск + цветное кольцо.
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
	_append_geo(verts, normals, colors, indices, disc, Transform3D.IDENTITY, Color(0.0, 0.0, 0.0, 0.3))

	var ring_color := Color(0.42, 0.66, 1.0, 0.55) if team == 0 else Color(1.0, 0.38, 0.3, 0.55)
	_append_geo(verts, normals, colors, indices, torus_mesh(1.38), Transform3D(Basis.IDENTITY, Vector3(0.0, 0.012, 0.0)), ring_color)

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
	_particle_mats[key] = m
	return m


static func _spawn_particles(parent: Node, point: Vector3, color: Color, amount: int, speed: float, spark: bool) -> void:
	if parent == null or not is_instance_valid(parent):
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
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.15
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


## Всплеск пепла при растворении.
static func ash_burst(parent: Node, point: Vector3, color: Color, amount := 12) -> void:
	_spawn_particles(parent, point, color, amount, 1.8, false)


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
