extends Node3D
## QA-сравнение анимаций: снимает серию кадров атаки героя (кодовая анимация).
## Кадры складываются в CAPTURE_DIR/anim_code_<i>.png для склейки в полосу.

const FRAMES := 8
const STEP := 0.075


func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = EnvKit.environment("camp")
	add_child(world)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(24.0, 24.0)
	ground.mesh = plane
	ground.material_override = EnvKit.ground_material("camp")
	ground.position.y = -0.02
	add_child(ground)

	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id("atlas")
	hero.team = 0
	hero.is_player = true
	hero.is_local = true
	add_child(hero)
	hero.global_position = Vector3.ZERO

	var cam := Camera3D.new()
	cam.fov = 38.0
	add_child(cam)
	cam.position = Vector3(2.6, 1.9, 3.2)
	cam.look_at(Vector3(0.0, 1.0, 0.0), Vector3.UP)

	var dir := OS.get_environment("CAPTURE_DIR")
	if dir == "":
		dir = "user://anim"
	DirAccess.make_dir_recursive_absolute(dir)

	await get_tree().create_timer(0.6).timeout
	hero.call("_play_attack_anim")
	for i in FRAMES:
		await get_tree().create_timer(STEP).timeout
		await RenderingServer.frame_post_draw
		var path := "%s/anim_code_%02d.png" % [dir, i]
		get_viewport().get_texture().get_image().save_png(path)
		print("ANIM %s" % path)
	get_tree().quit()
