extends Node3D
## Витрина каст-позы: HERO=kenta|rin|atlas, CAPTURE=path.


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	var hero_id := OS.get_environment("HERO")
	if hero_id == "":
		hero_id = "kenta"

	var ground := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(30, 0.2, 30)
	ground.mesh = gm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.24, 0.21)
	ground.material_override = mat
	add_child(ground)
	ground.position.y = -0.1

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -32, 0)
	sun.light_energy = 1.1
	add_child(sun)

	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id(hero_id)
	hero.team = 0
	hero.is_player = true
	hero.is_local = true
	add_child(hero)
	hero.global_position = Vector3(0, 0, 1.5)
	hero.level = 6
	hero.mana = 999.0

	var dummy := Dummy.new()
	dummy.team = 1
	add_child(dummy)
	dummy.global_position = Vector3(0, 0, -3.0)

	var cam := CameraRig.new()
	cam.target = hero
	cam.offset = Vector3(0, 5.4, 7.4)
	cam.pitch = -34.0
	add_child(cam)

	await get_tree().process_frame
	await get_tree().process_frame
	var index := int(OS.get_environment("CAST_INDEX"))
	var wait := 0.16
	var raw_wait := OS.get_environment("CAST_WAIT")
	if raw_wait.is_valid_float():
		wait = maxf(raw_wait.to_float(), 0.05)
	hero.cast_ability(index, dummy.global_position)
	await get_tree().create_timer(wait).timeout

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
	get_tree().quit()
