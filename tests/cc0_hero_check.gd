extends Node3D
## QA: CC0 Quaternius base character + UAL1 animation check.
## Loads the skinned glTF, transplants the UAL AnimationPlayer, drives
## Idle / Jog / Sword_Attack, and captures orthographic + gameplay shots.
##
## Run:
##   godot --path . res://tests/cc0_hero_check.tscn
## Optional: CAPTURE_DIR=<folder>

const BASE := "res://assets_src/thirdparty/quaternius/base/Superhero_Male_FullBody.gltf"
const UAL := "res://assets_src/thirdparty/quaternius/anim/ual1.glb"
const PREFIX := "cc0"

var sub: SubViewport
var world: Node3D
var cam: Camera3D
var model: Node3D
var ap: AnimationPlayer
var out_dir := ""
var p := "cc0"

var tris := 0
var surfaces := 0


func _ready() -> void:
	out_dir = OS.get_environment("CAPTURE_DIR")
	if out_dir == "":
		out_dir = OS.get_temp_dir().path_join("cc0_hero_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(480, 480)

	sub = SubViewport.new()
	sub.name = "ShotViewport"
	sub.size = Vector2i(820, 980)
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)

	world = Node3D.new()
	world.name = "World"
	sub.add_child(world)

	var we := WorldEnvironment.new()
	we.environment = EnvKit.environment("camp")
	world.add_child(we)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane
	ground.material_override = EnvKit.ground_material("camp")
	ground.position = Vector3(0.0, -0.015, 0.0)
	world.add_child(ground)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	world.add_child(sun)
	EnvKit.apply_lights(world, "camp")
	sun.shadow_enabled = false

	cam = Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.02
	cam.far = 40.0
	world.add_child(cam)
	cam.current = true

	var base_path := OS.get_environment("CC0_BASE")
	if base_path == "":
		base_path = BASE
	var prefix := OS.get_environment("CC0_PREFIX")
	if prefix == "":
		prefix = PREFIX
	p = prefix
	var t0 := Time.get_ticks_usec()
	var ps: PackedScene = load(base_path)
	model = ps.instantiate()
	world.add_child(model)
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0

	# Quaternius exports are in centimetres? Report the raw AABB before any fix.
	var box := _model_aabb(model)
	print("CC0 load_ms=%.1f aabb=%s height=%.3f" % [load_ms, box, box.size.y])
	# 16 units = 1 m in this project; glTF is already metric. Normalise to 1.8 m.
	if box.size.y > 0.01:
		var s := 1.8 / box.size.y
		model.scale = Vector3.ONE * s
		print("CC0 scale=%.4f" % s)

	_count_geometry(model)
	print("CC0 tris=%d surfaces=%d" % [tris, surfaces])

	var sk := model.find_child("Skeleton3D", true, false) as Skeleton3D
	print("CC0 skeleton bones=%d" % (sk.get_bone_count() if sk else 0))

	# Transplant the animation player from the UAL library. Track paths are
	# relative to the AnimationPlayer parent, so parent it to the model root.
	var ual_ps: PackedScene = load(UAL)
	var ual_root := ual_ps.instantiate()
	var ual_ap := _find_ap(ual_root)
	if ual_ap != null:
		ual_ap.get_parent().remove_child(ual_ap)
		model.add_child(ual_ap)
		ual_ap.root_node = NodePath("..")
		ap = ual_ap
		print("CC0 anims=%d" % ap.get_animation_list().size())
	else:
		print("CC0 FAIL: no AnimationPlayer in UAL")
	ual_root.free()

	_apply_cel(model)

	var atlas := OS.get_environment("CC0_ATLAS")
	if atlas != "":
		_swap_texture(model, "Ranger", load(atlas))
	var weapon := OS.get_environment("CC0_WEAPON")
	if weapon != "":
		_attach_weapon(model, weapon)

	# Idle pose for orthographic sheet, then gameplay and action poses.
	_play("Idle")
	await _shot_ortho("cc0_front.png", Vector3(0, 1.0, 4.0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("cc0_right.png", Vector3(4.0, 1.0, 0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("cc0_back.png", Vector3(0, 1.0, -4.0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("cc0_3q.png", Vector3(2.8, 1.7, 2.8), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("cc0_top.png", Vector3(0.7, 4.2, 0.9), Vector3(0, 0.9, 0), 2.15, Vector2i(430, 560))
	await _shot("cc0_hero.png", Vector3(2.1, 1.4, 3.0), Vector3(0.0, 0.97, -0.05), 36.0, Vector2i(900, 1120))
	await _shot("cc0_engine.png", Vector3(2.5, 3.0, 3.8), Vector3(0.0, 0.9, 0.0), 34.0, Vector2i(1000, 720))
	await _shot("cc0_detail.png", Vector3(0.42, 1.70, 1.05), Vector3(0.0, 1.60, 0.02), 30.0, Vector2i(900, 900))

	_play("Jog_Fwd")
	await _shot("cc0_jog.png", Vector3(2.4, 1.5, 3.2), Vector3(0.0, 0.9, 0.0), 36.0, Vector2i(900, 1120))
	_play("Sword_Attack")
	await _wait(0.35)
	await _shot("cc0_sword.png", Vector3(2.4, 1.6, 3.2), Vector3(0.0, 0.95, 0.0), 36.0, Vector2i(900, 1120))
	print("CC0 shots=%s" % out_dir)
	get_tree().quit()


func _play(name: String) -> void:
	if ap == null:
		return
	if not ap.has_animation(name):
		print("CC0 no anim ", name)
		return
	ap.play(name)
	ap.seek(0.0, true)


func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout


func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null


func _apply_cel(root: Node, atlas_path := "") -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var mesh := mi.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var src := mesh.surface_get_material(s)
				var albedo: Texture2D = null
				var mat_name := ""
				if src is BaseMaterial3D:
					var bm := src as BaseMaterial3D
					albedo = bm.albedo_texture
					mat_name = bm.resource_name
				if atlas_path != "" and mat_name.contains("Ranger"):
					albedo = load(atlas_path)
				var m := Cel.material("paint", Color(0.84, 0.86, 0.90), 1.0, 1.0, true, 3.0, 0.20, false)
				m.resource_name = mat_name
				m.set_shader_parameter("use_texture", albedo != null)
				if albedo != null:
					m.set_shader_parameter("albedo_tex", albedo)
				m.set_shader_parameter("texture_strength", 0.92)
				mi.set_surface_override_material(s, m)
		for c in n.get_children():
			stack.append(c)


func _swap_texture(root: Node, keyword: String, tex: Texture2D) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			for s in mi.get_surface_override_material_count():
				var m := mi.get_surface_override_material(s)
				if m is ShaderMaterial and String(m.resource_name).contains(keyword):
					(m as ShaderMaterial).set_shader_parameter("albedo_tex", tex)
		for c in n.get_children():
			stack.append(c)


func _attach_weapon(root: Node, path: String) -> void:
	var sk := root.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null:
		print("CC0 no skeleton for weapon")
		return
	var attach := BoneAttachment3D.new()
	attach.name = "WeaponHand"
	attach.bone_name = "hand_r"
	sk.add_child(attach)
	var ps: PackedScene = load(path)
	var w := ps.instantiate() as Node3D
	attach.add_child(w)
	w.scale = Vector3.ONE * 0.045
	w.rotation_degrees = Vector3(90, 0, 0)
	print("CC0 weapon=%s aabb=%s" % [path, _model_aabb(w)])


func _base_texture(mi: MeshInstance3D) -> Texture2D:
	var mesh := mi.mesh
	if mesh == null:
		return null
	for s in mesh.get_surface_count():
		var mat := mesh.surface_get_material(s)
		if mat is BaseMaterial3D:
			var bm := mat as BaseMaterial3D
			if bm.albedo_texture != null:
				return bm.albedo_texture
	return null


func _shot(file: String, pos: Vector3, target: Vector3, fov: float, size: Vector2i) -> void:
	sub.size = size
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.position = pos
	cam.look_at(target, Vector3.UP)
	await _frames()
	var img := sub.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("CC0 shot %s %s" % [file, img.get_size()])


func _shot_ortho(file: String, pos: Vector3, target: Vector3, view_size: float, size: Vector2i) -> void:
	sub.size = size
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view_size
	cam.position = pos
	cam.look_at(target, Vector3.UP)
	await _frames()
	var img := sub.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("CC0 shot %s %s" % [file, img.get_size()])


func _frames() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw


func _count_geometry(node: Node) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh is ArrayMesh:
				var am := mi.mesh as ArrayMesh
				surfaces += am.get_surface_count()
				for s in am.get_surface_count():
					var arrays := am.surface_get_arrays(s)
					var idx = arrays[Mesh.ARRAY_INDEX]
					if idx is PackedInt32Array and not idx.is_empty():
						tris += idx.size() / 3
					else:
						var verts = arrays[Mesh.ARRAY_VERTEX]
						if verts is PackedVector3Array:
							tris += verts.size() / 3
		_count_geometry(c)


func _model_aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = mi.global_transform * mi.get_aabb()
				box = b if first else box.merge(b)
				first = false
		for c in n.get_children():
			stack.append(c)
	return box

