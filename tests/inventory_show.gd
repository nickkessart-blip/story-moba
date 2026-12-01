extends Node3D


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame
	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id("kenta")
	hero.team = 0
	hero.is_player = true
	hero.is_local = true
	add_child(hero)
	hero.global_position = Vector3.ZERO
	await get_tree().process_frame
	Inventory.add_item("hammer")
	Inventory.add_item("plate")
	Inventory.add_item("cloak")
	Inventory.add_item("hourglass")
	Inventory.add_item("ember")
	Inventory.add_item("potion_hp", 3)
	Inventory.add_item("scroll_fire", 2)
	var ui := InventoryUI.new()
	ui.hero = hero
	ui.allow_stash = true
	ui.allow_vendor = true
	add_child(ui)
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()
