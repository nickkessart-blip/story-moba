class_name CaretakerVisual
extends RefCounted
## Процедурный «Смотритель» — эталон для сравнения пайплайнов.
## Это НЕ финальная модель и не подключено к хабу: только для витрины
## tests/model_showcase.tscn (code:caretaker).
##
## Рост ~1.85 м, origin в ногах, смотрит в -Z. Геометрия собрана из
## примитивов и одного лофта (подол мантии), по одному мешу на материал:
## 8 draw calls вместо 15 текстур у Blockbench-версии.

const TAU := 6.283185307179586
const EYE := Color(1.0, 0.72, 0.32)


static func build(parent: Node3D) -> void:
	if parent == null:
		return
	var root := Node3D.new()
	root.name = "CaretakerVisual"
	parent.add_child(root)

	# --- материалы: Cel.material, как у остальных кодовых моделей.
	var cloth := Cel.material("cloth", Color(0.38, 0.37, 0.26), 0.50, 1.0, true, 3.0, 0.16)
	var leather := Cel.material("leather", Color(0.26, 0.18, 0.12), 0.70, 0.85, true, 3.0, 0.12)
	var wood := Cel.material("bark", Color(0.44, 0.33, 0.22), 0.82, 0.8, true, 3.0, 0.10)
	var metal := Cel.material("metal", Color(0.54, 0.50, 0.40), 0.82, 0.85, true, 3.0, 0.20)
	var dark := Cel.material("flat", Color(0.010, 0.012, 0.018), 0.0, 0.2, false, 3.0, 0.0)
	var beard_mat := Cel.material("cloth", Color(0.48, 0.47, 0.42), 0.55, 1.3, true, 3.0, 0.06)
	var moss := Cel.material("stone", Color(0.29, 0.40, 0.22), 0.85, 0.30, true, 3.0, 0.10)
	var glow := EnvKit.emissive(EYE, 2.0)

	var cloth_parts: Array = []
	var leather_parts: Array = []
	var wood_parts: Array = []
	var metal_parts: Array = []
	var dark_parts: Array = []
	var beard_parts: Array = []
	var moss_parts: Array = []
	var glow_parts: Array = []

	# --- мантия/подол: три конуса с перекрытием, низ рваный лоскутами.
	cloth_parts.append([EnvKit.cylinder(0.300, 0.370, 0.54, 12), _xf(Vector3(0.0, 0.29, 0.0))])
	cloth_parts.append([EnvKit.cylinder(0.255, 0.315, 0.40, 12), _xf(Vector3(0.0, 0.70, 0.0))])
	cloth_parts.append([EnvKit.cylinder(0.235, 0.265, 0.32, 12), _xf(Vector3(0.0, 1.00, 0.0))])
	for i in 7:
		var ha := TAU * float(i) / 7.0 + 0.2
		cloth_parts.append([
			EnvKit.cylinder(0.012, 0.045, 0.11, 5),
			_xf(Vector3(sin(ha) * 0.355, 0.075, cos(ha) * 0.355)),
		])
	# торс и плечевая накидка
	cloth_parts.append([EnvKit.cylinder(0.285, 0.235, 0.52, 12), _xf(Vector3(0.0, 1.29, 0.0))])
	cloth_parts.append([EnvKit.cylinder(0.285, 0.445, 0.28, 12), _xf(Vector3(0.0, 1.42, 0.0))])
	leather_parts.append([EnvKit.cylinder(0.145, 0.150, 0.055, 10), _xf(Vector3(0.0, 1.545, 0.0))])
	# 6 свисающих лоскутов по краю накидки
	for i in 6:
		var ang := TAU * float(i) / 6.0 + 0.26
		cloth_parts.append([
			EnvKit.cylinder(0.018, 0.055, 0.17, 5),
			_xf(Vector3(sin(ang) * 0.405, 1.355, cos(ang) * 0.405), Vector3(8.0, 0.0, 0.0)),
		])

	# --- капюшон: сфера + козырёк + тёмное лицо + пик.
	cloth_parts.append([EnvKit.sphere(0.205, 0.44, 12, 6), _xf(Vector3(0.0, 1.64, 0.055))])
	cloth_parts.append([_torus(0.125, 0.180, 12, 6), _xf(Vector3(0.0, 1.63, -0.152), Vector3(90.0, 0.0, 0.0))])
	cloth_parts.append([EnvKit.box(Vector3(0.27, 0.05, 0.10)), _xf(Vector3(0.0, 1.735, -0.172), Vector3(-20.0, 0.0, 0.0))])
	cloth_parts.append([EnvKit.cylinder(0.02, 0.09, 0.13, 8), _xf(Vector3(0.0, 1.80, 0.115), Vector3(-24.0, 0.0, 0.0))])
	# лицо — плоский тёмный диск чуть впереди сферы, чтобы читался проём
	dark_parts.append([EnvKit.cylinder(0.142, 0.142, 0.012, 12), _xf(Vector3(0.0, 1.63, -0.159), Vector3(90.0, 0.0, 0.0))])
	# седая борода в проёме
	beard_parts.append([EnvKit.cylinder(0.012, 0.062, 0.15, 8), _xf(Vector3(0.0, 1.535, -0.166))])
	# глаза-угольки
	glow_parts.append([EnvKit.sphere(0.014, 0.028, 6, 3), _xf(Vector3(-0.046, 1.653, -0.171))])
	glow_parts.append([EnvKit.sphere(0.014, 0.028, 6, 3), _xf(Vector3(0.046, 1.653, -0.171))])

	# --- руки: рукав + манжета + кисть.
	var sh_l := Vector3(-0.305, 1.44, 0.0)
	var el_l := Vector3(-0.375, 1.15, -0.035)
	var hd_l := Vector3(-0.452, 0.95, -0.065)
	var sh_r := Vector3(0.305, 1.44, 0.0)
	var el_r := Vector3(0.372, 1.14, -0.02)
	var hd_r := Vector3(0.332, 0.88, -0.10)
	cloth_parts.append(_limb(sh_l, el_l, 0.075, 0.064, 10))
	cloth_parts.append(_limb(el_l, hd_l, 0.064, 0.052, 10))
	cloth_parts.append(_limb(sh_r, el_r, 0.075, 0.064, 10))
	cloth_parts.append(_limb(el_r, hd_r, 0.064, 0.052, 10))
	leather_parts.append([EnvKit.cylinder(0.066, 0.062, 0.055, 8), _xf(Vector3(-0.428, 1.02, -0.056))])
	leather_parts.append([EnvKit.cylinder(0.066, 0.062, 0.055, 8), _xf(Vector3(0.352, 0.96, -0.088))])
	leather_parts.append([EnvKit.box(Vector3(0.105, 0.10, 0.115)), _xf(Vector3(-0.452, 0.95, -0.065))])
	leather_parts.append([EnvKit.box(Vector3(0.105, 0.10, 0.115)), _xf(Vector3(0.332, 0.88, -0.10))])

	# --- пояс, перевязь, сумка и книга.
	leather_parts.append([EnvKit.cylinder(0.248, 0.248, 0.075, 12), _xf(Vector3(0.0, 1.06, 0.0))])
	leather_parts.append([EnvKit.box(Vector3(0.055, 0.70, 0.022)), _xf(Vector3(0.0, 1.29, -0.253), Vector3(0.0, 0.0, 38.0))])
	leather_parts.append([EnvKit.box(Vector3(0.055, 0.70, 0.022)), _xf(Vector3(0.0, 1.29, -0.248), Vector3(0.0, 0.0, -38.0))])
	leather_parts.append([EnvKit.box(Vector3(0.13, 0.16, 0.09)), _xf(Vector3(0.30, 0.89, -0.10))])
	leather_parts.append([EnvKit.box(Vector3(0.14, 0.045, 0.10)), _xf(Vector3(0.30, 0.975, -0.10))])
	leather_parts.append([EnvKit.box(Vector3(0.115, 0.15, 0.055)), _xf(Vector3(-0.245, 0.86, 0.02), Vector3(0.0, 0.0, 8.0))])
	metal_parts.append([EnvKit.box(Vector3(0.105, 0.065, 0.022)), _xf(Vector3(0.0, 1.06, -0.248))])
	metal_parts.append([EnvKit.box(Vector3(0.022, 0.035, 0.018)), _xf(Vector3(0.30, 0.955, -0.148))])
	# сапоги
	leather_parts.append([EnvKit.box(Vector3(0.145, 0.13, 0.27)), _xf(Vector3(-0.15, 0.065, -0.27))])
	leather_parts.append([EnvKit.box(Vector3(0.145, 0.13, 0.27)), _xf(Vector3(0.15, 0.065, -0.27))])

	# --- посох.
	wood_parts.append([EnvKit.cylinder(0.028, 0.037, 1.70, 8), _xf(Vector3(-0.47, 0.87, -0.06))])
	wood_parts.append([EnvKit.sphere(0.048, 0.09, 8, 4), _xf(Vector3(-0.47, 1.05, -0.06))])
	metal_parts.append(_limb(Vector3(-0.47, 1.72, -0.06), Vector3(-0.35, 1.72, -0.06), 0.021, 0.021, 6))
	metal_parts.append([EnvKit.cylinder(0.044, 0.044, 0.035, 8), _xf(Vector3(-0.47, 1.37, -0.06))])
	metal_parts.append([EnvKit.cylinder(0.044, 0.044, 0.035, 8), _xf(Vector3(-0.47, 0.32, -0.06))])

	# --- фонарь: клетка, крыша, угли, ореол.
	var lx := -0.35
	var lz := -0.075
	metal_parts.append([EnvKit.box(Vector3(0.20, 0.035, 0.20)), _xf(Vector3(lx, 1.60, lz))])
	metal_parts.append([EnvKit.box(Vector3(0.17, 0.035, 0.17)), _xf(Vector3(lx, 1.34, lz))])
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			metal_parts.append([
				EnvKit.box(Vector3(0.024, 0.26, 0.024)),
				_xf(Vector3(lx + sx * 0.083, 1.47, lz + sz * 0.083)),
			])
	metal_parts.append([EnvKit.cylinder(0.0, 0.135, 0.085, 8), _xf(Vector3(lx, 1.64, lz))])
	metal_parts.append([_torus(0.014, 0.036, 6, 4), _xf(Vector3(lx, 1.705, lz), Vector3(90.0, 0.0, 0.0))])
	glow_parts.append([EnvKit.sphere(0.060, 0.16, 8, 4), _xf(Vector3(lx, 1.47, lz))])
	# мох на плече и капюшоне
	moss_parts.append([EnvKit.sphere(0.062, 0.035, 7, 3), _xf(Vector3(-0.27, 1.585, 0.06))])
	moss_parts.append([EnvKit.sphere(0.045, 0.026, 6, 3), _xf(Vector3(-0.115, 1.735, 0.135))])

	_add(root, "Cloth", cloth_parts, cloth)
	_add(root, "Leather", leather_parts, leather)
	_add(root, "Wood", wood_parts, wood)
	_add(root, "Metal", metal_parts, metal)
	_add(root, "FaceVoid", dark_parts, dark)
	_add(root, "Beard", beard_parts, beard_mat)
	_add(root, "Moss", moss_parts, moss)
	_add(root, "Embers", glow_parts, glow)
	_add_halo(root, Vector3(lx, 1.47, lz))


static func _add(parent: Node3D, node_name: String, parts: Array, mat: Material) -> void:
	if parts.is_empty():
		return
	var mesh := EnvKit._merge(parts) as ArrayMesh
	if mesh == null or mesh.get_surface_count() == 0:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _add_halo(parent: Node3D, pos: Vector3) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = EnvKit.soft_texture(64, Color(1.0, 0.72, 0.35))
	mat.albedo_color = Color(1.0, 0.92, 0.78, 0.45)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.65, 0.30)
	mat.emission_energy_multiplier = 1.4
	var quad := QuadMesh.new()
	quad.size = Vector2(0.78, 0.78)
	var mi := MeshInstance3D.new()
	mi.name = "LanternHalo"
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	parent.add_child(mi)


static func _limb(a: Vector3, b: Vector3, r_bottom: float, r_top: float, sides := 10) -> Array:
	var dir := b - a
	var basis := Basis(Quaternion(Vector3.UP, dir.normalized()))
	return [EnvKit.cylinder(r_top, r_bottom, dir.length(), sides), Transform3D(basis, (a + b) * 0.5)]


static func _xf(pos: Vector3, rot := Vector3.ZERO) -> Transform3D:
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	return Transform3D(basis, pos)


static func _torus(inner: float, outer: float, rings: int, ring_segments: int) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = rings
	t.ring_segments = ring_segments
	return t
