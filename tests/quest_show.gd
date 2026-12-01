extends Node3D


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	Quests.clear_all()
	Inventory.clear_all()
	await get_tree().process_frame
	Quests.accept("side_hunter")
	Quests.track("side_hunter")
	Quests.accept("side_save_villagers")
	EventBus.villager_rescued.emit(2)
	Quests.accept("side_artifact")
	EventBus.artifact_charge.emit(70, 100, "Артефакт")
	Quests.complete("main_prologue")
	add_child(QuestJournalUI.new())
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.0).timeout
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()
