extends Node3D
## QA: спавнит EscortUnit в чистой сцене, печатает дерево визуала и движение
## по пути. Ловит случаи, когда .bbmodel не загрузился, визуал скрыт или
## юнит не идёт по точкам.

func _ready() -> void:
	var world := WorldEnvironment.new()
	world.environment = EnvKit.environment("camp")
	add_child(world)

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40.0, 40.0)
	ground.mesh = plane
	ground.material_override = EnvKit.ground_material("camp")
	ground.position.y = -0.02
	add_child(ground)

	var escort := EscortUnit.new()
	escort.team = 0
	escort.path = [Vector3(-6.0, 0.0, 0.0), Vector3(6.0, 0.0, 0.0)]
	add_child(escort)
	escort.global_position = Vector3(-6.0, 0.0, 0.0)

	var cam := Camera3D.new()
	cam.fov = 42.0
	add_child(cam)
	cam.position = Vector3(0.0, 9.0, 11.0)
	cam.look_at(Vector3(0.0, 0.6, 0.0), Vector3.UP)

	await get_tree().process_frame
	_dump(escort, 0)

	for i in 4:
		await get_tree().create_timer(1.0).timeout
		print("ESCORT t=%d pos=%s vel=%s path_index=%d" % [i + 1, escort.global_position, escort.velocity, escort.path_index])

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
	get_tree().quit()


func _dump(node: Node, depth: int) -> void:
	var line := "%s%s (%s)" % ["  ".repeat(depth), node.name, node.get_class()]
	if node is Node3D:
		var n3 := node as Node3D
		line += " pos=%s scl=%s rot=%s vis=%s" % [n3.position, n3.scale, n3.rotation_degrees, n3.visible]
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var surfaces := 0
		if mi.mesh is ArrayMesh:
			surfaces = (mi.mesh as ArrayMesh).get_surface_count()
		line += " surfaces=%d aabb=%s" % [surfaces, mi.get_aabb()]
	print(line)
	for child in node.get_children():
		_dump(child, depth + 1)
