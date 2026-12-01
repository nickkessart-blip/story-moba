extends Node3D
## QA: production HeroAvatar on a real Hero (Kenta), close-up.
## Verifies build_hero -> HeroAvatar, materials, katana attach, UAL idle/attack.
##
##   godot --path . res://tests/hero_avatar_check.tscn
## Optional: CAPTURE_DIR=<folder>

var sub: SubViewport
var world: Node3D
var cam: Camera3D
var hero: Hero
var out_dir := ""


func _ready() -> void:
	out_dir = OS.get_environment("CAPTURE_DIR")
	if out_dir == "":
		out_dir = OS.get_temp_dir().path_join("hero_avatar_shots")
	DirAccess.make_dir_recursive_absolute(out_dir)
	get_window().size = Vector2i(480, 480)

	sub = SubViewport.new()
	sub.size = Vector2i(820, 980)
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	world = Node3D.new()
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
	EnvKit.apply_lights(world, "camp")

	cam = Camera3D.new()
	cam.fov = 32.0
	cam.near = 0.02
	cam.far = 40.0
	world.add_child(cam)
	cam.current = true

	var hero_id := OS.get_environment("AVATAR_HERO")
	if hero_id == "":
		hero_id = "kenta"
	hero = Hero.new()
	hero.hero_def = Catalog.hero_by_id(hero_id)
	hero.team = 0
	hero.is_player = false
	hero.spawn_point = Vector3.ZERO
	world.add_child(hero)
	hero.global_position = Vector3.ZERO

	await get_tree().process_frame
	await get_tree().process_frame

	var avatar := hero.visual_root.find_child("HeroAvatar", true, false) as HeroAvatar
	print("AVATARCHECK avatar=%s" % avatar)
	if avatar != null:
		print("AVATARCHECK scale=%s weapon=%s skel_bones=%d ap=%s" % [
			avatar.scale, avatar.weapon, avatar.skeleton.get_bone_count() if avatar.skeleton else 0, avatar.ap])
		if avatar.weapon != null:
			var box := _aabb(avatar.weapon)
			print("AVATARCHECK weapon_aabb=%s" % box)
		var sk := avatar.skeleton
		if sk != null:
			for bn in ["hand_r", "head", "spine_03"]:
				var idx := sk.find_bone(bn)
				print("AVATARCHECK bone %s idx=%d pos=%s" % [bn, idx, sk.get_bone_global_pose(idx).origin if idx >= 0 else Vector3.ZERO])

	await _shot(hero_id + "_hero.png", Vector3(1.9, 1.45, 2.7), Vector3(0.0, 0.95, 0.0), 34.0, Vector2i(900, 1120))
	await _shot(hero_id + "_3q.png", Vector3(2.6, 1.7, 2.6), Vector3(0.0, 1.0, 0.0), 40.0, Vector2i(900, 1000))
	await _shot(hero_id + "_back.png", Vector3(0.0, 1.5, -3.0), Vector3(0.0, 1.0, 0.0), 40.0, Vector2i(900, 1000))
	await _shot(hero_id + "_top.png", Vector3(0.9, 4.0, 1.1), Vector3(0.0, 0.9, 0.0), 38.0, Vector2i(900, 900))
	await _shot(hero_id + "_face.png", Vector3(0.35, 1.72, 0.95), Vector3(0.0, 1.62, 0.0), 28.0, Vector2i(900, 900))
	await _shot(hero_id + "_hand.png", Vector3(-1.25, 1.35, 1.55), Vector3(-0.35, 1.0, 0.1), 30.0, Vector2i(900, 900))

	# force a melee swing on the avatar
	if avatar != null and avatar.ap != null:
		avatar._play_oneshot(String(avatar.cfg.get("attack", "Sword_Attack")), 0.5)
		await get_tree().create_timer(0.22).timeout
		await _shot(hero_id + "_swing.png", Vector3(2.2, 1.6, 3.0), Vector3(0.0, 1.0, 0.0), 36.0, Vector2i(900, 1120))

	print("AVATARCHECK shots=%s" % out_dir)

	# skin switch: 0 (CC0) -> 1 (parts) -> 0 (CC0) must not duplicate avatars
	Game.skin_index = 1
	hero.refresh_skin()
	await get_tree().process_frame
	await _shot(hero_id + "_skin1.png", Vector3(2.1, 1.4, 3.0), Vector3(0.0, 0.97, 0.0), 34.0, Vector2i(900, 1120))
	var after_parts := _count_avatars(hero.visual_root)
	Game.skin_index = 0
	hero.refresh_skin()
	await get_tree().process_frame
	var after_cc0 := _count_avatars(hero.visual_root)
	print("AVATARCHECK skins avatars(parts)=%d avatars(cc0)=%d" % [after_parts, after_cc0])
	get_tree().quit()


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
	print("AVATARCHECK shot %s" % file)


func _count_avatars(root: Node) -> int:
	var n := 0
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is HeroAvatar:
			n += 1
		for c in node.get_children():
			stack.append(c)
	return n


func _aabb(root: Node) -> AABB:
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
