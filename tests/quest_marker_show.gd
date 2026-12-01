extends Node3D
## Витрина маркеров квестов на карте: сдача, активный и доступный квест.


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	Progress.data["missions"] = {}
	Quests.clear_all()
	Quests.accept("side_artifact")
	Quests.complete("main_prologue")

	var ui := MissionSelectUI.new()
	add_child(ui)
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()
