extends Node3D
## QA рига Лиса: грузит heroes/lis_parts.bbmodel через BBModel.load_parts,
## ставит 3/4-камеру и снимает три позы (A-pose, замах, шаг) в один лист.
##
## Запуск:
##   godot --audio-driver Dummy --path . res://tests/lis_parts_check.tscn
## Переменные:
##   LIS_SHEET=1  — дополнительно front/right/3q 512 -> docs/models/lis_parts_sheet.png
##   LIS_HERO=1   — дополнительно 3/4 768 -> docs/models/lis_parts_hero.png
##   CAPTURE_DIR  — куда писать PNG (по умолчанию res://docs/models)
##
## Пивоты в .bbmodel заданы абсолютными origin, а загрузчик держит группы в
## identity; поэтому поза задаётся как T(origin) * R * T(-origin) — ровно так,
## как Blockbench вращает группу вокруг её пивота.

const MODEL := "res://assets_src/models/heroes/lis_parts.bbmodel"
const DEFAULT_DIR := "res://docs/models"

const ORIGINS := {
	"BodyPivot": Vector3(0.0, 14.4, 0.0),
	"Head": Vector3(0.0, 25.2, 0.0),
	"CloakPivot": Vector3(0.0, 22.72, -2.24),
	"ArmL": Vector3(-4.8, 23.52, 0.0),
	"ElbowL": Vector3(-4.8, 19.04, 0.0),
	"WeaponL": Vector3(-4.8, 13.92, 0.4),
	"ArmR": Vector3(4.8, 23.52, 0.0),
	"ElbowR": Vector3(4.8, 19.04, 0.0),
	"WeaponR": Vector3(4.8, 13.92, 0.4),
	"LegL": Vector3(-2.4, 14.4, 0.0),
	"KneeL": Vector3(-2.4, 8.0, 0.16),
	"FootL": Vector3(-2.4, 1.6, 0.32),
	"LegR": Vector3(2.4, 14.4, 0.0),
	"KneeR": Vector3(2.4, 8.0, 0.16),
	"FootR": Vector3(2.4, 1.6, 0.32),
}

# Градусы. Ноль — авторская A-поза.
const POSES := [
	{
		"name": "A-pose",
		"rot": {},
	},
	{
		"name": "Замах",
		"rot": {
			"BodyPivot": Vector3(0.0, -16.0, 4.0),
			"ArmR": Vector3(-104.0, 0.0, -14.0),
			"ElbowR": Vector3(-32.0, 0.0, 0.0),
			"ArmL": Vector3(24.0, 0.0, 10.0),
			"ElbowL": Vector3(-12.0, 0.0, 0.0),
			"LegL": Vector3(-18.0, 0.0, 0.0),
			"KneeL": Vector3(22.0, 0.0, 0.0),
			"LegR": Vector3(12.0, 0.0, 0.0),
			"KneeR": Vector3(6.0, 0.0, 0.0),
			"CloakPivot": Vector3(-14.0, 0.0, 0.0),
			"Head": Vector3(4.0, 10.0, 0.0),
		},
	},
	{
		"name": "Шаг",
		"rot": {
			"BodyPivot": Vector3(0.0, 7.0, 1.5),
			"ArmL": Vector3(-26.0, 0.0, 4.0),
			"ArmR": Vector3(20.0, 0.0, -4.0),
			"ElbowR": Vector3(-18.0, 0.0, 0.0),
			"LegL": Vector3(-34.0, 0.0, 0.0),
			"KneeL": Vector3(40.0, 0.0, 0.0),
			"FootL": Vector3(-12.0, 0.0, 0.0),
			"LegR": Vector3(22.0, 0.0, 0.0),
			"KneeR": Vector3(4.0, 0.0, 0.0),
			"CloakPivot": Vector3(-9.0, 0.0, 0.0),
			"Head": Vector3(-2.0, -5.0, 0.0),
		},
	},
]

var parts: Node3D
var vp: SubViewport
var cam: Camera3D
var out_dir := DEFAULT_DIR
var rest: Dictionary = {}


func _ready() -> void:
	var raw_dir := OS.get_environment("CAPTURE_DIR")
	if raw_dir != "":
		out_dir = raw_dir
	DirAccess.make_dir_recursive_absolute(out_dir)

	_build_stage()

	var t0 := Time.get_ticks_usec()
	parts = BBModel.load_parts(MODEL)
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	if parts == null:
		push_error("LIS: не удалось загрузить %s" % MODEL)
		get_tree().quit(1)
		return
	vp.add_child(parts)

	print("LIS load_ms=%.2f meshes=%d tris=%d nodes=%d" % [
		load_ms, _mesh_count(parts), _tri_count(parts), _node_count(parts)])
	print("LIS aabb=%s" % _aabb_text(parts))
	_capture_rest()
	for name in ORIGINS:
		if not rest.has(name):
			push_warning("LIS: нет группы %s" % name)
	await _frames(2)
	print("LIS aabb_rest=%s" % _aabb_text(parts))

	var frames: Array[Image] = []
	for i in POSES.size():
		var pose: Dictionary = POSES[i]
		_apply_pose(pose["rot"])
		await _frames(2)
		var img: Image = vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		var one := "%s/_lis_pose_%d.png" % [out_dir, i]
		img.save_png(one)
		frames.append(img)
		print("POSE %-8s aabb=%s -> %s" % [pose["name"], _aabb_text(parts), one])

	if not frames.is_empty():
		var w: int = frames[0].get_width()
		var h: int = frames[0].get_height()
		var sheet := Image.create(w * frames.size(), h, false, Image.FORMAT_RGB8)
		for i in frames.size():
			sheet.blit_rect(frames[i], Rect2i(0, 0, w, h), Vector2i(i * w, 0))
		var sheet_path := out_dir + "/lis_parts_pose.png"
		sheet.save_png(sheet_path)
		print("LIS sheet %s (%dx%d)" % [sheet_path, sheet.get_width(), sheet.get_height()])

	_apply_pose({})
	if OS.get_environment("LIS_SHEET") == "1":
		await _render_views()
	if OS.get_environment("LIS_HERO") == "1":
		await _render_hero()

	get_tree().quit()


func _build_stage() -> void:
	vp = SubViewport.new()
	vp.name = "Stage"
	vp.size = Vector2i(512, 512)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.transparent_bg = false
	add_child(vp)

	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.085, 0.095, 0.115)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.60, 0.70)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world.environment = env
	vp.add_child(world)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(160.0, 160.0)
	ground.mesh = plane
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.085, 0.092, 0.108)
	mat.roughness = 0.95
	ground.material_override = mat
	ground.position.y = -0.005
	vp.add_child(ground)

	vp.add_child(_light(Vector3(2.4, 3.2, 2.6), Color(1.0, 0.96, 0.90), 1.55))
	vp.add_child(_light(Vector3(-2.8, 1.6, 1.4), Color(0.72, 0.80, 1.0), 0.60))
	vp.add_child(_light(Vector3(0.4, 2.2, -3.4), Color(1.0, 0.86, 0.72), 1.05))

	cam = Camera3D.new()
	cam.fov = 36.0
	cam.look_at_from_position(Vector3(1.95, 1.16, 2.62), Vector3(0.0, 0.98, 0.0), Vector3.UP)
	vp.add_child(cam)
	cam.current = true


func _light(dir: Vector3, color: Color, energy: float) -> DirectionalLight3D:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.shadow_enabled = dir.z > 0.0
	light.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP)
	return light


func _capture_rest() -> void:
	# Загрузчик уже расставил группы: их локальный transform — T(origin-parent_origin).
	# Запоминаем его как позу покоя и дальше вращаем только вокруг локального пивота.
	for name in ORIGINS:
		var node := _find_named(parts, name)
		if node != null:
			rest[name] = node.transform


func _apply_pose(rot: Dictionary) -> void:
	for name in ORIGINS:
		var node := _find_named(parts, name)
		if node == null:
			continue
		var base: Transform3D = rest.get(name, Transform3D())
		var angles: Vector3 = rot.get(name, Vector3.ZERO)
		node.transform = _around_pivot(base.origin, angles) * base


func _around_pivot(pivot: Vector3, deg: Vector3) -> Transform3D:
	var b := Basis.from_euler(Vector3(deg_to_rad(deg.x), deg_to_rad(deg.y), deg_to_rad(deg.z)), EULER_ORDER_ZYX)
	return Transform3D(Basis(), pivot) * Transform3D(b, Vector3.ZERO) * Transform3D(Basis(), -pivot)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _render_views() -> void:
	var views := [
		{"name": "front", "pos": Vector3(0.0, 0.98, 3.15)},
		{"name": "right", "pos": Vector3(3.15, 0.98, 0.0)},
		{"name": "three-quarter", "pos": Vector3(2.23, 0.98, 2.23)},
	]
	var imgs: Array[Image] = []
	for v in views:
		cam.look_at_from_position(v["pos"], Vector3(0.0, 0.92, 0.0), Vector3.UP)
		await _frames(2)
		var img: Image = vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.save_png("%s/_lis_view_%s.png" % [out_dir, v["name"]])
		imgs.append(img)
	var w: int = imgs[0].get_width()
	var h: int = imgs[0].get_height()
	var sheet := Image.create(w * imgs.size(), h, false, Image.FORMAT_RGB8)
	for i in imgs.size():
		sheet.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i(i * w, 0))
	var path := out_dir + "/lis_parts_sheet.png"
	sheet.save_png(path)
	print("LIS views %s (%dx%d)" % [path, sheet.get_width(), sheet.get_height()])


func _render_hero() -> void:
	var old_size := vp.size
	vp.size = Vector2i(768, 768)
	cam.fov = 35.0
	cam.look_at_from_position(Vector3(1.95, 1.06, 2.40), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	await _frames(3)
	var img: Image = vp.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.save_png(out_dir + "/lis_parts_hero.png")
	print("LIS hero %s/lis_parts_hero.png (768)" % out_dir)
	vp.size = old_size


func _find_named(node: Node, name: String) -> Node3D:
	if node.name == name:
		return node as Node3D
	for child in node.get_children():
		var hit := _find_named(child, name)
		if hit != null:
			return hit
	return null


func _mesh_count(node: Node) -> int:
	var n := 1 if node is MeshInstance3D else 0
	for child in node.get_children():
		n += _mesh_count(child)
	return n


func _node_count(node: Node) -> int:
	var n := 1
	for child in node.get_children():
		n += _node_count(child)
	return n


func _tri_count(node: Node) -> int:
	var tris := 0
	if node is MeshInstance3D and node.mesh is ArrayMesh:
		var am := node.mesh as ArrayMesh
		for s in am.get_surface_count():
			var arrays := am.surface_get_arrays(s)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx is PackedInt32Array and not idx.is_empty():
				tris += idx.size() / 3
			else:
				var verts = arrays[Mesh.ARRAY_VERTEX]
				if verts is PackedVector3Array:
					tris += verts.size() / 3
	for child in node.get_children():
		tris += _tri_count(child)
	return tris


func _aabb(node: Node3D) -> AABB:
	var acc: Array = [true, AABB()]
	_collect_aabb(node, Transform3D(), acc)
	return acc[1] if not acc[0] else AABB()


func _collect_aabb(node: Node, xform: Transform3D, acc: Array) -> void:
	for child in node.get_children():
		var child_xform := xform
		if child is Node3D:
			child_xform = xform * (child as Node3D).transform
		if child is MeshInstance3D and (child as MeshInstance3D).mesh != null:
			var box: AABB = child_xform * (child as MeshInstance3D).get_aabb()
			if acc[0]:
				acc[1] = box
				acc[0] = false
			else:
				acc[1] = (acc[1] as AABB).merge(box)
		if child.get_child_count() > 0:
			_collect_aabb(child, child_xform, acc)


func _aabb_text(node: Node3D) -> String:
	var b := _aabb(node)
	return "min(%.2f %.2f %.2f) max(%.2f %.2f %.2f)" % [
		b.position.x, b.position.y, b.position.z,
		b.position.x + b.size.x, b.position.y + b.size.y, b.position.z + b.size.z]
