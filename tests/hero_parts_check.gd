extends Node3D
## QA: Kenta parts rig check (heroes/kenta_parts.bbmodel).
## Loads the part hierarchy, drives BodyPivot/Arm/Elbow/Leg/Knee pivots into
## three poses, verifies that segments stay connected, and saves screenshots
## (three poses, six orthographic views, hero, gameplay, face detail) to temp.
##
## Run:
##   godot --path . res://tests/hero_parts_check.tscn
## Optional: CAPTURE_DIR=<folder>

const MODEL := "res://assets_src/models/heroes/kenta_parts.bbmodel"

var sub: SubViewport
var world: Node3D
var cam: Camera3D
var parts: Node3D
var out_dir := ""

var tris := 0
var surfaces := 0


func _ready() -> void:
	out_dir = OS.get_environment("CAPTURE_DIR")
	if out_dir == "":
		out_dir = OS.get_temp_dir().path_join("kenta_parts_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)

	var win := get_window()
	win.size = Vector2i(480, 480)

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
	ground.name = "Ground"
	var plane := PlaneMesh.new()
	plane.size = Vector2(30.0, 30.0)
	ground.mesh = plane
	ground.material_override = EnvKit.ground_material("camp")
	ground.position = Vector3(0.0, -0.015, 0.0)
	world.add_child(ground)

	# soft contact shadow (loader meshes cast no shadows, and real shadows
	# produced acne on the flat ground in gl_compatibility)
	var blob := MeshInstance3D.new()
	var blob_plane := PlaneMesh.new()
	blob_plane.size = Vector2(1.15, 0.75)
	blob.mesh = blob_plane
	var blob_mat := StandardMaterial3D.new()
	blob_mat.albedo_texture = EnvKit.radial_texture(128, Color(0.01, 0.015, 0.012, 0.55))
	blob_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blob_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blob_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	blob.material_override = blob_mat
	blob.position = Vector3(0.0, 0.006, 0.15)
	world.add_child(blob)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-46.0, 38.0, 0.0)
	world.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-30.0, 205.0, 0.0)
	world.add_child(fill)
	EnvKit.apply_lights(world, "camp")
	sun.shadow_enabled = false

	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 32.0
	cam.near = 0.02
	cam.far = 40.0
	world.add_child(cam)
	cam.current = true

	var t0 := Time.get_ticks_usec()
	parts = BBModel.load_parts(MODEL)
	var load_ms := (Time.get_ticks_usec() - t0) / 1000.0
	if parts == null:
		print("KENTA FAIL: load_parts returned null")
		get_tree().quit(1)
		return
	world.add_child(parts)

	# enable shadows for the showcase (loader disables them by default)
	_enable_shadows(parts)
	_count_geometry(parts)
	var box := _model_aabb(parts)
	print("KENTA load_ms=%.1f tris=%d surfaces=%d aabb=%s" % [load_ms, tris, surfaces, box])

	var body := parts.get_node_or_null("BodyPivot") as Node3D
	var arm_r := parts.get_node_or_null("BodyPivot/ArmR") as Node3D
	var elbow_r := parts.get_node_or_null("BodyPivot/ArmR/ElbowR") as Node3D
	var weapon_r := parts.get_node_or_null("BodyPivot/ArmR/ElbowR/WeaponR") as Node3D
	var leg_l := parts.get_node_or_null("BodyPivot/LegL") as Node3D
	var leg_r := parts.get_node_or_null("BodyPivot/LegR") as Node3D
	var knee_l := parts.get_node_or_null("BodyPivot/LegL/KneeL") as Node3D
	var knee_r := parts.get_node_or_null("BodyPivot/LegR/KneeR") as Node3D
	var cloak := parts.get_node_or_null("BodyPivot/CloakPivot") as Node3D
	for pair in [["BodyPivot", body], ["ArmR", arm_r], ["ElbowR", elbow_r], ["WeaponR", weapon_r],
			["LegL", leg_l], ["LegR", leg_r], ["KneeL", knee_l], ["KneeR", knee_r], ["CloakPivot", cloak]]:
		if pair[1] == null:
			print("KENTA FAIL missing node ", pair[0])
			get_tree().quit(1)
			return
		print("KENTA node %-10s origin=%s rot=%s" % [pair[0], (pair[1] as Node3D).position, (pair[1] as Node3D).rotation_degrees])

	# ---- pose A: rest
	_set_pose(body, arm_r, elbow_r, leg_l, leg_r, knee_l, knee_r, cloak, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
	await _shot("kenta_pose_a.png", Vector3(2.15, 1.42, 3.15), Vector3(0.0, 0.98, 0.0), 36.0, Vector2i(820, 980))
	_rig_check("A", weapon_r)

	# ---- pose B: windup (right arm raised forward, elbow bent, torso twisted)
	_set_pose(body, arm_r, elbow_r, leg_l, leg_r, knee_l, knee_r, cloak,
		Vector3(4, -20, 0), Vector3(-96, 16, -10), Vector3(-72, 0, 0),
		Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(10, 0, 0))
	await _shot("kenta_pose_b.png", Vector3(2.7, 1.72, 4.0), Vector3(0.0, 1.2, 0.0), 45.0, Vector2i(820, 980))
	_rig_check("B", weapon_r)

	# ---- pose C: step (left leg forward, right leg back, arm counter-swing)
	_set_pose(body, arm_r, elbow_r, leg_l, leg_r, knee_l, knee_r, cloak,
		Vector3(3, 8, 0), Vector3(-22, 8, 0), Vector3(-24, 0, 0),
		Vector3(-28, 0, 0), Vector3(24, 0, 0), Vector3(34, 0, 0), Vector3(18, 0, 0), Vector3(-8, 0, 0))
	await _shot("kenta_pose_c.png", Vector3(2.15, 1.42, 3.15), Vector3(0.0, 0.98, 0.0), 36.0, Vector2i(820, 980))
	_rig_check("C", weapon_r)
	print("KENTA poseC feet=%s / %s" % [
		_hand_pos(parts.get_node("BodyPivot/LegL/KneeL/FootL")), _hand_pos(parts.get_node("BodyPivot/LegR/KneeR/FootR"))])

	# ---- six orthographic views for the contact sheet
	_set_pose(body, arm_r, elbow_r, leg_l, leg_r, knee_l, knee_r, cloak,
		Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0),
		Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0), Vector3(0, 0, 0))
	await _shot_ortho("kenta_front.png", Vector3(0, 1.0, 4.0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("kenta_right.png", Vector3(4.0, 1.0, 0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("kenta_back.png", Vector3(0, 1.0, -4.0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("kenta_left.png", Vector3(-4.0, 1.0, 0), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("kenta_3q.png", Vector3(2.8, 1.7, 2.8), Vector3(0, 1.0, 0), 2.15, Vector2i(430, 560))
	await _shot_ortho("kenta_top.png", Vector3(0.7, 4.2, 0.9), Vector3(0, 0.9, 0), 2.15, Vector2i(430, 560))

	# ---- hero, gameplay-like and face detail
	await _shot("kenta_hero.png", Vector3(2.1, 1.4, 3.0), Vector3(0.0, 0.97, -0.05), 36.0, Vector2i(900, 1120))
	await _shot("kenta_engine.png", Vector3(2.5, 3.0, 3.8), Vector3(0.0, 0.9, 0.0), 34.0, Vector2i(1000, 720))
	await _shot("kenta_detail.png", Vector3(0.42, 1.70, 1.05), Vector3(0.0, 1.60, 0.02), 30.0, Vector2i(900, 900))
	await _shot("kenta_feet.png", Vector3(0.62, 0.34, 0.95), Vector3(0.0, 0.12, 0.18), 32.0, Vector2i(900, 700))
	print("KENTA shots=%s" % out_dir)
	get_tree().quit()


func _set_pose(body: Node3D, arm_r: Node3D, elbow_r: Node3D, leg_l: Node3D, leg_r: Node3D,
		knee_l: Node3D, knee_r: Node3D, cloak: Node3D,
		body_r: Vector3, arm_r_r: Vector3, elbow_r_r: Vector3,
		leg_l_r: Vector3, leg_r_r: Vector3, knee_l_r: Vector3, knee_r_r: Vector3, cloak_r: Vector3) -> void:
	body.rotation_degrees = body_r
	arm_r.rotation_degrees = arm_r_r
	elbow_r.rotation_degrees = elbow_r_r
	leg_l.rotation_degrees = leg_l_r
	leg_r.rotation_degrees = leg_r_r
	knee_l.rotation_degrees = knee_l_r
	knee_r.rotation_degrees = knee_r_r
	cloak.rotation_degrees = cloak_r


func _shot(file: String, pos: Vector3, target: Vector3, fov: float, size: Vector2i) -> void:
	sub.size = size
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.position = pos
	cam.look_at(target, Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("KENTA shot %s %s" % [file, img.get_size()])


func _shot_ortho(file: String, pos: Vector3, target: Vector3, view_size: float, size: Vector2i) -> void:
	sub.size = size
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = view_size
	cam.position = pos
	cam.look_at(target, Vector3.UP)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := sub.get_texture().get_image()
	img.save_png(out_dir.path_join(file))
	print("KENTA shot %s %s" % [file, img.get_size()])


func _enable_shadows(node: Node) -> void:
	for c in node.get_children():
		if c is MeshInstance3D:
			(c as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		_enable_shadows(c)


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


func _hand_pos(node: Node3D) -> Vector3:
	return node.global_position


func _rig_check(label: String, weapon_r: Node3D) -> void:
	var box := _mesh_aabb_in(world, weapon_r)
	var hand := weapon_r.global_position
	print("KENTA pose%s hand=%s sword_min_y=%.3f hand_in_weapon=%s" % [
		label, hand, box.position.y, str(box.has_point(hand))])


func _mesh_aabb_in(root: Node3D, node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for c in node.get_children():
		if c is MeshInstance3D:
			var mi := c as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = mi.global_transform * mi.get_aabb()
				box = b if first else box.merge(b)
				first = false
	return box


func _model_aabb(model: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [model]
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
