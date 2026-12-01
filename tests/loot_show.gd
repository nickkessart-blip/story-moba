extends Node3D
## Визуальная проверка моделей лута (не автотест логики).


func _ready() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 2.0, 3.6)
	cam.rotation_degrees = Vector3(-22.0, 0.0, 0.0)
	add_child(cam)
	cam.current = true
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_energy = 1.1
	add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = EnvKit.environment("camp")
	add_child(env)

	var kinds := ["gold", "nugget", "potion", "scroll", "torch", "lantern", "pickaxe", "copper"]
	for i in kinds.size():
		var row := float(i / 4)
		var col := float(i % 4)
		LootDrop.spawn(self, Vector3((col - 1.5) * 0.9, 0.0, (row - 0.5) * 0.9), String(kinds[i]), 3)

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.2).timeout
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()
