extends Node3D
## Витрина талантов Атласа с выбранными рядами 1–2.


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	var st := Progress.hero_state("atlas")
	st["level"] = 9
	st["talent_picks"] = {1: "atlas_ricochet", 2: "atlas_shield"}

	var h := Hero.new()
	h.hero_def = Catalog.hero_by_id("atlas")
	h.team = 0
	h.is_player = true
	h.is_local = true
	add_child(h)
	h.global_position = Vector3.ZERO
	await get_tree().process_frame

	var ui := TalentUI.new()
	ui.hero = h
	add_child(ui)
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()
