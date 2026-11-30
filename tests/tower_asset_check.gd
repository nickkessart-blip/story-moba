extends Node3D
## QA: asset-based tower visual (WatchTower_FirstAge_Level1).

var sub: SubViewport
var cam: Camera3D


func _ready() -> void:
	var out := OS.get_environment("CAPTURE_DIR")
	if out == "":
		out = OS.get_temp_dir().path_join("tower_asset")
	DirAccess.make_dir_recursive_absolute(out)
	sub = SubViewport.new()
	sub.size = Vector2i(900, 700)
	sub.own_world_3d = true
	sub.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sub)
	var world := Node3D.new()
	sub.add_child(world)
	var we := WorldEnvironment.new()
	we.environment = EnvKit.environment("camp")
	world.add_child(we)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	ground.mesh = pm
	ground.material_override = EnvKit.ground_material("camp")
	world.add_child(ground)
	EnvKit.apply_lights(world, "camp")
	cam = Camera3D.new()
	cam.fov = 40
	world.add_child(cam)
	cam.look_at_from_position(Vector3(7, 6, 10), Vector3(0, 2, 0), Vector3.UP)
	cam.current = true
	var t0 := Tower.new()
	t0.team = 0
	t0.body_color = Color(0.3, 0.6, 1.0)
	world.add_child(t0)
	t0.global_position = Vector3(-2.4, 0, 0)
	var t1 := Tower.new()
	t1.team = 1
	t1.body_color = Color(1.0, 0.35, 0.3)
	world.add_child(t1)
	t1.global_position = Vector3(2.4, 0, 0)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	sub.get_texture().get_image().save_png(out.path_join("towers.png"))
	print("TOWER_CHECK saved ", out)
	get_tree().quit()
