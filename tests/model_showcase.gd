extends Node3D
## QA-витрина .bbmodel: ставит модель(и) на каменный подиум, снимает 3/4-ракурс
## камерой игры и сохраняет PNG. Нужна, чтобы проверять модели в движке, а не
## только в Blockbench.
##
## Запуск:
##   $env:BB_SHOWCASE="res://assets_src/models/props/shrine_lantern.bbmodel"
##   $env:CAPTURE="C:\...\shot.png"
##   godot --path . res://tests/model_showcase.tscn
## Несколько моделей — через запятую, они встанут в ряд.

const SPACING := 2.2


func _ready() -> void:
	var world := WorldEnvironment.new()
	world.name = "ShowcaseEnv"
	world.environment = EnvKit.environment("camp")
	add_child(world)

	var ground := MeshInstance3D.new()
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(60.0, 60.0)
	ground.mesh = plane
	ground.material_override = EnvKit.ground_material("camp")
	ground.position = Vector3(0.0, -0.02, 0.0)
	add_child(ground)

	var paths := _paths()
	if paths.is_empty():
		paths = [
			"res://assets_src/models/props/shrine_lantern.bbmodel",
			"res://assets_src/models/props/escort_cart.bbmodel",
		]
	var placed: Array = []
	for i in paths.size():
		var model: Node3D = null
		var t0 := Time.get_ticks_usec()
		if paths[i].begins_with("code:"):
			model = _spawn_code(paths[i].substr(5))
		else:
			model = BBModel.load_model(paths[i])
		var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
		if model == null:
			push_warning("Showcase: не удалось загрузить %s" % paths[i])
			continue
		add_child(model)
		model.set_meta("bb_path", paths[i])
		placed.append(model)
		print("SHOWCASE %s ms=%.2f surfaces=%d" % [paths[i], load_ms, _surface_count(model)])

	if placed.is_empty():
		get_tree().quit()
		return

	# Раскладываем по X, выравниваем по земле и по глубине.
	var lift := 0.0
	var lift_raw := OS.get_environment("BB_LIFT")
	if lift_raw != "" and lift_raw.is_valid_float():
		lift = lift_raw.to_float()
	var total := 0.0
	var boxes: Array = []
	var widest := 0.0
	var deepest := 0.0
	for model in placed:
		var box: AABB = _model_aabb(model)
		boxes.append(box)
		total += box.size.x
		widest = maxf(widest, box.size.x)
		deepest = maxf(deepest, box.size.z)

	var columns := 0
	var grid_raw := OS.get_environment("BB_GRID")
	if grid_raw != "" and grid_raw.is_valid_int():
		columns = maxi(grid_raw.to_int(), 1)

	var max_height := 0.0
	var max_depth := 0.0
	if columns > 0:
		# Сетка для обзора ростера: ряды по columns.
		var rows := int(ceil(float(placed.size()) / float(columns)))
		var gap := 0.8
		for i in placed.size():
			var box: AABB = boxes[i]
			var model: Node3D = placed[i]
			var col := i % columns
			var row := i / columns
			var x := (float(col) - float(columns - 1) * 0.5) * (widest + gap)
			var z := (float(row) - float(rows - 1) * 0.5) * (deepest + gap)
			model.position = Vector3(x - box.position.x, -box.position.y + lift, z - box.position.z)
			max_height = maxf(max_height, box.size.y)
			max_depth = maxf(max_depth, box.size.z)
		total = float(columns) * (widest + gap)
		max_depth = float(rows) * (deepest + gap)
	else:
		var cursor := -total * 0.5
		for i in placed.size():
			var box: AABB = boxes[i]
			var model: Node3D = placed[i]
			model.position = Vector3(cursor - box.position.x, -box.position.y + lift, -box.position.z)
			cursor += box.size.x + SPACING
			max_height = maxf(max_height, box.size.y)
			max_depth = maxf(max_depth, box.size.z)

	var cam := Camera3D.new()
	cam.name = "ShowcaseCamera"
	cam.fov = 40.0
	add_child(cam)
	var center := Vector3(0.0, max_height * 0.48, 0.0)
	var span := maxf(total + SPACING * maxf(placed.size() - 1, 0) + max_depth, max_height * 1.5)
	if columns > 0:
		span = maxf(maxf(total, max_depth) * 1.05, max_height * 1.5)
	var view := OS.get_environment("BB_VIEW")
	if view == "top":
		# Игровая top-down камера: смотрим почти сверху, как в матче.
		cam.position = center + Vector3(span * 0.12, span * 1.35, span * 0.62)
	elif view == "side":
		cam.position = center + Vector3(span * 1.2, span * 0.22, 0.0)
	elif view == "front":
		cam.position = center + Vector3(0.0, span * 0.30, span * 1.25)
	elif view == "face":
		# Лицо модели (модели смотрят в −Z): камера со стороны −Z.
		cam.position = center + Vector3(span * 0.55, span * 0.42, -span * 1.20)
	else:
		cam.position = center + Vector3(span * 1.05, span * 0.52, span * 1.15)
	cam.look_at(center, Vector3.UP)

	if OS.get_environment("BB_LABELS") == "1":
		_add_labels(placed)

	var capture := OS.get_environment("CAPTURE")
	if capture == "":
		return
	var delay := 0.6
	var raw := OS.get_environment("CAPTURE_DELAY")
	if raw != "" and raw.is_valid_float():
		delay = maxf(raw.to_float(), 0.05)
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(capture)
	print("CAPTURE %s" % capture)
	get_tree().quit()


## Процедурные («кодовые») модели для сравнения с Blockbench.
## code:barrel | code:crate | code:tent | code:caretaker
## code:hero              — Атлас, стандартный скин
## code:hero:<id>:<skin>  — любой герой и скин, например code:hero:rin:2
func _spawn_code(kind: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Code_%s" % kind
	var bits := kind.split(":")
	match bits[0]:
		"barrel":
			_add_mesh(root, EnvKit.barrel_mesh(), EnvKit.wood_material("camp"))
		"crate":
			_add_mesh(root, EnvKit.crate_mesh(), EnvKit.wood_material("camp"))
		"tent":
			_add_mesh(root, EnvKit.tent_mesh(), EnvKit.cloth_material("camp"))
		"caretaker":
			var script: Script = load("res://scripts/world/caretaker_visual.gd") if ResourceLoader.exists("res://scripts/world/caretaker_visual.gd") else null
			if script != null:
				script.call("build", root)
		"hero":
			var hero_id := bits[1] if bits.size() > 1 else "atlas"
			var skin := int(bits[2]) if bits.size() > 2 else 0
			UnitSilhouette.build_hero(root, Color(0.55, 0.62, 0.72), hero_id, skin)
		_:
			root.queue_free()
			return null
	return root


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _surface_count(model: Node) -> int:
	var total := 0
	if model is MeshInstance3D:
		var mi := model as MeshInstance3D
		if mi.mesh is ArrayMesh:
			total += (mi.mesh as ArrayMesh).get_surface_count()
	for child in model.get_children():
		total += _surface_count(child)
	return total


func _add_labels(models: Array) -> void:
	for model in models:
		var label := Label3D.new()
		label.text = str(model.get_meta("bb_path", "")).get_file().get_basename()
		label.font_size = 48
		label.outline_size = 12
		label.modulate = Color(1.0, 0.92, 0.7)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.pixel_size = 0.0016
		label.position = Vector3.ZERO
		model.add_child(label)
		var box := _model_aabb(model)
		label.position = Vector3(box.position.x + box.size.x * 0.5, box.position.y + box.size.y + 0.25, box.position.z + box.size.z * 0.5)


func _paths() -> Array:
	var raw := OS.get_environment("BB_SHOWCASE")
	var out: Array = []
	for part in raw.split(",", false):
		var p := part.strip_edges()
		if p != "":
			out.append(p)
	return out


func _model_aabb(model: Node3D) -> AABB:
	var acc: Array = [true, AABB()]
	_collect_aabb(model, Transform3D(), acc)
	if acc[0]:
		return AABB(Vector3.ZERO, Vector3.ONE)
	return acc[1]


func _collect_aabb(node: Node, xform: Transform3D, acc: Array) -> void:
	for child in node.get_children():
		var child_xform := xform
		if child is Node3D:
			child_xform = xform * (child as Node3D).transform
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = child_xform * mi.get_aabb()
				if acc[0]:
					acc[1] = b
					acc[0] = false
				else:
					acc[1] = (acc[1] as AABB).merge(b)
		if child.get_child_count() > 0:
			_collect_aabb(child, child_xform, acc)
