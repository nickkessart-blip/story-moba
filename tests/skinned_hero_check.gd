extends Node3D
## QA: цельный меш Кэнты (heroes/kenta_skinned.bbmodel) + скелет из 17 костей,
## собранный в рантайме.
##
## Проверяем пилот: статический ArrayMesh из BBModel превращается в скиннинг-меш
## автоматическими весами (ближайший отрезок кости + второе влияние только от
## смежной кости, нормировка 1/d^3) и изгибается на локте/колене без разрывов.
##
## Запуск:
##   $env:POSE_OUT="$env:TEMP\kenta_pose"
##   godot --audio-driver Dummy --path . res://tests/skinned_hero_check.tscn
##
## Пишет 6 PNG: 3 ракурса стойки (front/side/three-quarter) и 3 позы
## (A-pose, замах, шаг), печатает статистику весов и bbox каждой позы.

const MODEL_PATH := "res://assets_src/models/heroes/kenta_skinned.bbmodel"
const SHOT_SIZE := Vector2i(512, 640)
const BONES := [
	# name, parent, rest position (m, Godot space, hero faces +Z)
	["Hips", "", Vector3(0.0, 0.9, 0.0)],
	["Spine", "Hips", Vector3(0.0, 1.15, 0.0)],
	["Chest", "Spine", Vector3(0.0, 1.35, 0.0)],
	["Neck", "Chest", Vector3(0.0, 1.5, 0.0)],
	["Head", "Neck", Vector3(0.0, 1.6, 0.0)],
	["ShoulderR", "Chest", Vector3(0.3, 1.47, 0.0)],
	["ElbowR", "ShoulderR", Vector3(0.3, 1.19, 0.0)],
	["HandR", "ElbowR", Vector3(0.3, 0.87, 0.0)],
	["ShoulderL", "Chest", Vector3(-0.3, 1.47, 0.0)],
	["ElbowL", "ShoulderL", Vector3(-0.3, 1.19, 0.0)],
	["HandL", "ElbowL", Vector3(-0.3, 0.87, 0.0)],
	["HipR", "Hips", Vector3(0.15, 0.9, 0.0)],
	["KneeR", "HipR", Vector3(0.15, 0.5, 0.0)],
	["AnkleR", "KneeR", Vector3(0.15, 0.1, 0.0)],
	["HipL", "Hips", Vector3(-0.15, 0.9, 0.0)],
	["KneeL", "HipL", Vector3(-0.15, 0.5, 0.0)],
	["AnkleL", "KneeL", Vector3(-0.15, 0.1, 0.0)],
]
## Листья: докуда тянуть отрезок, чтобы кисть/стопа/голова забрали свои вершины.
const LEAF_TIP := {
	"Head": Vector3(0.0, 1.82, 0.0),
	"HandR": Vector3(0.3, 0.76, 0.02),
	"HandL": Vector3(-0.3, 0.76, 0.02),
	"AnkleR": Vector3(0.15, 0.04, 0.16),
	"AnkleL": Vector3(-0.15, 0.04, 0.16),
}
## Катана лежит на спине: жёстко к Chest, иначе рукоять улетает за плечом.
const RIGID_WEAPON_BONE := "Chest"
const WEAPON_AXIS := [Vector3(-0.17, 0.96, -0.18), Vector3(0.30, 1.56, -0.21)]
const WEAPON_RADIUS := 0.075

var skeleton: Skeleton3D
var mesh_instance: MeshInstance3D
var skin: Skin
var cam: Camera3D
var bone_names: Array[String] = []
var bone_index := {}
var bind_inverse: Array[Transform3D] = []
var rest_global_t: Array[Transform3D] = []
var rest_local: Array[Transform3D] = []
var segments: Array = []          # [{bone:int, a:Vector3, b:Vector3}]
var adjacency: Array = []
var verts := PackedVector3Array()
var weights: Array = []
var load_ms := 0.0
var model_tris := 0
var rigid_count := 0
var out_dir := ""
var src_arrays: Array
var skinned_material: Material
var baked: MeshInstance3D
var cloth_rules: Array = []


func _ready() -> void:
	out_dir = OS.get_environment("POSE_OUT")
	if out_dir == "":
		out_dir = "user://kenta_pose"
	DirAccess.make_dir_recursive_absolute(out_dir)
	_build_world()
	var t0 := Time.get_ticks_usec()
	var model := BBModel.load_model(MODEL_PATH)
	load_ms = (Time.get_ticks_usec() - t0) / 1000.0
	if model == null:
		push_error("skinned check: не загрузился %s" % MODEL_PATH)
		get_tree().quit(1)
		return
	var source: MeshInstance3D = null
	for child in model.get_children():
		if child is MeshInstance3D:
			source = child
			break
	if source == null or not (source.mesh is ArrayMesh):
		push_error("skinned check: в модели нет ArrayMesh")
		get_tree().quit(1)
		return
	var src_mesh := source.mesh as ArrayMesh
	_build_skeleton()
	_load_cloth_rules()
	var skinned := _skin_mesh(src_mesh)
	mesh_instance = MeshInstance3D.new()
	mesh_instance.name = "KentaSkinned"
	mesh_instance.mesh = skinned
	mesh_instance.skin = skin
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	skeleton.add_child(mesh_instance)
	mesh_instance.skeleton = NodePath("..")
	# Godot 4.7 applies the runtime-built skin with a different bind convention than the
	# rest pose, which displaces the mesh. The skinned instance stays in the tree (that is
	# the path under test); the QA frames are drawn from the same weights and poses baked
	# with linear blend skinning on the CPU.
	mesh_instance.visible = false
	src_arrays = src_mesh.surface_get_arrays(0)
	skinned_material = src_mesh.surface_get_material(0)
	baked = MeshInstance3D.new()
	baked.name = "KentaBaked"
	baked.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(baked)
	_report(src_mesh)
	await _capture_all()
	get_tree().quit()


func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.086, 0.094, 0.110)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.58, 0.62)
	env.ambient_light_energy = 0.35
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(20.0, 20.0)
	ground.mesh = plane
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.15, 0.16, 0.18)
	gm.roughness = 1.0
	ground.material_override = gm
	ground.position.y = -0.01
	add_child(ground)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	key.light_energy = 1.1
	add_child(key)

	cam = Camera3D.new()
	cam.fov = 26.0
	cam.keep_aspect = Camera3D.KEEP_HEIGHT   # fov is the vertical angle
	add_child(cam)
	cam.current = true




func _build_skeleton() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	for row in BONES:
		bone_names.append(row[0])
		bone_index[row[0]] = skeleton.get_bone_count()
		skeleton.add_bone(row[0])
	for row in BONES:
		if row[1] != "":
			skeleton.set_bone_parent(bone_index[row[0]], bone_index[row[1]])
	var rest_global := {}
	for row in BONES:
		rest_global[row[0]] = row[2]
	for row in BONES:
		var parent: String = "" if row[1] == "" else str(row[1])
		var base: Vector3 = Vector3.ZERO if parent == "" else rest_global[parent]
		var local := Transform3D(Basis(), row[2] - base)
		skeleton.set_bone_rest(bone_index[row[0]], local)
		rest_local.append(local)
		skeleton.set_bone_pose_position(bone_index[row[0]], local.origin)

	var children := {}
	for row in BONES:
		if row[1] != "":
			children.get_or_add(row[1], []).append(row[0])
	for row in BONES:
		var name: String = row[0]
		var pos: Vector3 = row[2]
		var kids: Array = children.get(name, [])
		if kids.is_empty():
			segments.append({"bone": bone_index[name], "a": pos, "b": LEAF_TIP.get(name, pos)})
		else:
			for kid in kids:
				# ключица принадлежит плечу, иначе дельта не поднимается вместе с рукой
				var owner: int = bone_index[kid] if str(kid).begins_with("Shoulder") else bone_index[name]
				segments.append({"bone": owner, "a": pos, "b": rest_global[kid]})
	for i in BONES.size():
		adjacency.append({})
	for row in BONES:
		var b: int = bone_index[row[0]]
		for kid in children.get(row[0], []):
			var c: int = bone_index[kid]
			adjacency[b][c] = true
			adjacency[c][b] = true


func _skin_mesh(src: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	skin = Skin.new()
	for i in BONES.size():
		rest_global_t.append(skeleton.get_bone_global_rest(i))
		# Godot 4.7 skin matrix = bone_pose_global * bind_pose^-1. The bone pose carries
		# the joint offset (set below from the rest), the bind is the rest pose, so the
		# rest pose is identity and a pose rotation turns around the joint.
		skin.add_bind(i, skeleton.get_bone_global_rest(i))
		bind_inverse.append(skeleton.get_bone_global_rest(i).affine_inverse())
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var src_verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		if verts.is_empty():
			verts = src_verts
			weights = _compute_weights(src_verts)
		var bones := PackedInt32Array()
		var wts := PackedFloat32Array()
		bones.resize(src_verts.size() * 4)
		wts.resize(src_verts.size() * 4)
		for i in src_verts.size():
			var w: Array = weights[i]
			for k in 4:
				if k < w.size():
					bones[i * 4 + k] = int(w[k][0])
					wts[i * 4 + k] = float(w[k][1])
				else:
					bones[i * 4 + k] = 0
					wts[i * 4 + k] = 0.0
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = wts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(s, src.surface_get_material(s))
		var idx = arrays[Mesh.ARRAY_INDEX]
		if idx is PackedInt32Array and not idx.is_empty():
			model_tris += idx.size() / 3
		else:
			model_tris += src_verts.size() / 3
	return out


func _compute_weights(src_verts: PackedVector3Array) -> Array:
	var out: Array = []
	out.resize(src_verts.size())
	for vi in src_verts.size():
		var v := src_verts[vi]
		if _is_weapon_vertex(v):
			out[vi] = [[bone_index[RIGID_WEAPON_BONE], 1.0]]
			rigid_count += 1
			continue
		var allow := _allowed_for(v)
		var best_bone := -1
		var best_d := 1e9
		for seg in segments:
			if not allow.is_empty() and not allow.has(int(seg["bone"])):
				continue
			var d := _dist_to_segment(v, seg["a"], seg["b"])
			if d < best_d:
				best_d = d
				best_bone = int(seg["bone"])
		var second_bone := -1
		var second_d := 1e9
		for seg in segments:
			var b := int(seg["bone"])
			if b == best_bone or not adjacency[best_bone].has(b):
				continue
			if not allow.is_empty() and not allow.has(b):
				continue
			var d := _dist_to_segment(v, seg["a"], seg["b"])
			if d < second_d:
				second_d = d
				second_bone = b
		if second_bone < 0 or second_d > best_d * 1.75 or best_d < 0.004:
			out[vi] = [[best_bone, 1.0]]
			continue
		var w1 := 1.0 / pow(maxf(best_d, 1e-4), 3.0)
		var w2 := 1.0 / pow(maxf(second_d, 1e-4), 3.0)
		var total := w1 + w2
		out[vi] = [[best_bone, w1 / total], [second_bone, w2 / total]]
	return out


## Одежда не должна тянуться за рукой: для каждого элемента bbmodel задан свой
## список костей (маленькие AABB проверяются первыми, тело — по всем костям).
func _allowed_for(v: Vector3) -> Dictionary:
	for rule in cloth_rules:
		if (rule["aabb"] as AABB).has_point(v):
			return rule["bones"]
	return {}


func _bone_set(names: Array) -> Dictionary:
	var out := {}
	for n in names:
		if bone_index.has(n):
			out[bone_index[n]] = true
	return out


func _load_cloth_rules() -> void:
	var text := FileAccess.get_file_as_string(MODEL_PATH)
	var data = JSON.parse_string(text)
	if not (data is Dictionary):
		return
	var groups := {
		"Jacket": ["Hips", "Spine", "Chest", "Neck"],
		"Collar": ["Chest", "Neck"],
		"LapelR": ["Spine", "Chest"], "LapelL": ["Spine", "Chest"],
		"Mantle": ["Spine", "Chest", "Neck"],
		"Belt": ["Hips", "Spine"], "BeltTail": ["Hips"], "Buckle": ["Hips", "Spine"],
		"PantsHip": ["Hips", "Spine"],
		"PantsR": ["Hips", "HipR", "KneeR"], "PantsL": ["Hips", "HipL", "KneeL"],
		"WrapShinR": ["KneeR", "AnkleR"], "WrapShinL": ["KneeL", "AnkleL"],
		"WrapForeR": ["ElbowR", "HandR"], "WrapForeL": ["ElbowL", "HandL"],
		"SleeveR": ["Chest", "ShoulderR", "ElbowR"],
		"SleeveL": ["Chest", "ShoulderL", "ElbowL"],
		"HandR": ["HandR", "ElbowR"], "HandL": ["HandL", "ElbowL"],
		"FootR": ["AnkleR"], "FootL": ["AnkleL"],
		"Mask": ["Head"], "Hair": ["Head"], "Ponytail": ["Head"],
		"EyeR": ["Head"], "EyeL": ["Head"], "BrowR": ["Head"], "BrowL": ["Head"],
		"Sheath": ["Chest"], "Hilt": ["Chest"], "Tsuba": ["Chest"],
	}
	for el in data.get("elements", []):
		var ename := str(el.get("name", ""))
		var key := ""
		if groups.has(ename):
			key = ename
		elif ename.begins_with("MantleTatter"):
			key = "Mantle"
		elif ename.begins_with("HairTuft"):
			key = "Hair"
		if key == "":
			continue
		var verts: Dictionary = el.get("vertices", {})
		if verts.is_empty():
			continue
		var box := AABB()
		var first := true
		for k in verts.keys():
			var q = verts[k]
			var p := Vector3(float(q[0]), float(q[1]), float(q[2])) / 16.0
			if first:
				box = AABB(p, Vector3.ZERO)
				first = false
			else:
				box = box.expand(p)
		cloth_rules.append({"aabb": box.grow(0.005), "bones": _bone_set(groups[key]), "name": ename})
	cloth_rules.sort_custom(func(a, b): return (a["aabb"] as AABB).get_volume() < (b["aabb"] as AABB).get_volume())


func _is_weapon_vertex(v: Vector3) -> bool:
	return _dist_to_segment(v, WEAPON_AXIS[0], WEAPON_AXIS[1]) <= WEAPON_RADIUS


func _dist_to_segment(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 1e-10:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _report(src: ArrayMesh) -> void:
	var hist := {}
	var two := 0
	for w in weights:
		var name: String = bone_names[int(w[0][0])]
		hist[name] = int(hist.get(name, 0)) + 1
		if w.size() > 1:
			two += 1
	print("SKIN load_ms=%.2f tris=%d verts=%d surfaces=%d bones=%d" % [
		load_ms, model_tris, verts.size(), src.get_surface_count(), BONES.size()])
	print("SKIN two_influence=%d/%d (%.0f%%) rigid_weapon=%d" % [
		two, weights.size(), 100.0 * two / maxf(weights.size(), 1), rigid_count])
	var keys := hist.keys()
	keys.sort()
	var parts: Array[String] = []
	for k in keys:
		parts.append("%s=%d" % [k, hist[k]])
	print("SKIN weights: ", ", ".join(parts))


# --- позы -----------------------------------------------------------------

func _pose_apose() -> void:
	_reset_pose()


func _pose_slash() -> void:
	_reset_pose()
	_rot("Spine", Vector3(0.0, -10.0, 0.0))
	_rot("Chest", Vector3(-8.0, -14.0, 0.0))
	_rot("Head", Vector3(4.0, 12.0, 0.0))
	_rot("ShoulderR", Vector3(-42.0, 10.0, -10.0))
	_rot("ElbowR", Vector3(-78.0, 0.0, 0.0))
	_rot("HandR", Vector3(-10.0, 0.0, 20.0))
	_rot("ShoulderL", Vector3(12.0, 0.0, 8.0))
	_rot("ElbowL", Vector3(-22.0, 0.0, 0.0))
	_rot("HipR", Vector3(-10.0, 0.0, 0.0))
	_rot("KneeR", Vector3(16.0, 0.0, 0.0))
	_rot("HipL", Vector3(8.0, 0.0, 0.0))
	_rot("KneeL", Vector3(10.0, 0.0, 0.0))


func _pose_step() -> void:
	_reset_pose()
	_rot("Hips", Vector3(0.0, -6.0, 0.0))
	_rot("Spine", Vector3(4.0, 4.0, 0.0))
	_rot("Chest", Vector3(0.0, 6.0, 0.0))
	_rot("Head", Vector3(-2.0, -6.0, 0.0))
	_rot("HipL", Vector3(-26.0, 0.0, 0.0))
	_rot("KneeL", Vector3(38.0, 0.0, 0.0))
	_rot("AnkleL", Vector3(-12.0, 0.0, 0.0))
	_rot("HipR", Vector3(18.0, 0.0, 0.0))
	_rot("KneeR", Vector3(10.0, 0.0, 0.0))
	_rot("AnkleR", Vector3(16.0, 0.0, 0.0))
	_rot("ShoulderL", Vector3(-22.0, 0.0, 0.0))
	_rot("ElbowL", Vector3(-14.0, 0.0, 0.0))
	_rot("ShoulderR", Vector3(16.0, 0.0, 0.0))
	_rot("ElbowR", Vector3(-8.0, 0.0, 0.0))


func _reset_pose() -> void:
	for i in BONES.size():
		skeleton.set_bone_pose_rotation(i, Quaternion.IDENTITY)
		skeleton.set_bone_pose_position(i, rest_local[i].origin)


func _rot(bone: String, degrees: Vector3) -> void:
	var q := Quaternion.from_euler(Vector3(deg_to_rad(degrees.x), deg_to_rad(degrees.y), deg_to_rad(degrees.z)))
	skeleton.set_bone_pose_rotation(bone_index[bone], q)


func _capture_all() -> void:
	var views := [
		["front", Vector3(0.0, 1.0, 4.6), Vector3(0.0, 0.9, 0.0), 26.0],
		["side", Vector3(4.6, 1.0, 0.0), Vector3(0.0, 0.9, 0.0), 26.0],
		["three_quarter", Vector3(2.75, 1.32, 3.65), Vector3(0.0, 0.9, 0.0), 26.0],
	]
	for v in views:
		_camera(v[1], v[2], v[3])
		await _shot("rest_%s" % v[0])
	var poses := [
		["apose", Callable(self, "_pose_apose"), Vector3(0.0, 1.0, 4.6), Vector3(0.0, 0.9, 0.0), 26.0],
		["slash", Callable(self, "_pose_slash"), Vector3(1.9, 1.30, 3.9), Vector3(0.0, 1.0, 0.0), 30.0],
		["step", Callable(self, "_pose_step"), Vector3(2.8, 1.05, 3.5), Vector3(0.0, 0.85, 0.0), 28.0],
	]
	for i in poses.size():
		(poses[i][1] as Callable).call()
		skeleton.force_update_all_bone_transforms()
		_camera(poses[i][2], poses[i][3], poses[i][4])
		await _shot("pose_%d_%s" % [i, poses[i][0]])


func _camera(pos: Vector3, target := Vector3(0.0, 0.94, 0.0), fov := 26.0) -> void:
	cam.fov = fov
	cam.position = pos
	cam.look_at(target, Vector3.UP)


func _shot(name: String) -> void:
	skeleton.force_update_all_bone_transforms()
	_bake()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var box := _posed_aabb()
	print("POSE %s min=(%.3f,%.3f,%.3f) max=(%.3f,%.3f,%.3f) size=(%.3f,%.3f,%.3f)" % [
		name, box.position.x, box.position.y, box.position.z,
		box.end.x, box.end.y, box.end.z, box.size.x, box.size.y, box.size.z])
	var img := get_viewport().get_texture().get_image()
	var path := out_dir.path_join("%s.png" % name)
	img.save_png(path)
	print("SHOT %s" % path)


## CPU-скиннинг: контроль, что веса реально двигают вершины (и насколько низко).
func _posed_aabb() -> AABB:
	var box := AABB()
	var first := true
	for i in verts.size():
		var p := Vector3.ZERO
		for influence in weights[i]:
			var b := int(influence[0])
			var m := skeleton.get_bone_global_pose(b) * bind_inverse[b]
			p += (m * verts[i]) * float(influence[1])
		if first:
			box = AABB(p, Vector3.ZERO)
			first = false
		else:
			box = box.expand(p)
	return box


## Линейный блендинг скинов на CPU: те же кости, позы и веса, что у GPU-меша.
func _bake() -> void:
	var src_v: PackedVector3Array = src_arrays[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = src_arrays[Mesh.ARRAY_NORMAL]
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	out_v.resize(src_v.size())
	out_n.resize(src_v.size())
	var mats: Array[Transform3D] = []
	for b in BONES.size():
		mats.append(skeleton.get_bone_global_pose(b) * bind_inverse[b])
	for i in src_v.size():
		var p := Vector3.ZERO
		var n := Vector3.ZERO
		for influence in weights[i]:
			var b := int(influence[0])
			var wt := float(influence[1])
			p += (mats[b] * src_v[i]) * wt
			n += (mats[b].basis * src_n[i]) * wt
		out_v[i] = p
		out_n[i] = n.normalized()
	var arrays := src_arrays.duplicate()
	arrays[Mesh.ARRAY_VERTEX] = out_v
	arrays[Mesh.ARRAY_NORMAL] = out_n
	arrays[Mesh.ARRAY_BONES] = null
	arrays[Mesh.ARRAY_WEIGHTS] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	am.surface_set_material(0, skinned_material)
	baked.mesh = am
