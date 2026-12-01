extends Node3D
## QA журнала квестов: принятие, счётчики, завершение, награда, UI.

var fails := 0


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	Progress.data["embers"] = 0
	Quests.clear_all()
	Inventory.clear_all()
	await get_tree().process_frame

	await _test_kill_quest()
	await _test_villagers()
	await _test_charge()
	await _test_main()
	await _test_ui()

	print("QA_QUEST %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _test_kill_quest() -> void:
	_check("accept hunter", Quests.accept("side_hunter"))
	var enemy := Minion.new()
	enemy.team = 1
	add_child(enemy)
	await get_tree().process_frame
	for i in 20:
		EventBus.unit_died.emit(enemy, null)
	await get_tree().process_frame
	_check("hunter completed", Quests.status("side_hunter") == "completed")
	var before := Progress.embers()
	_check("claim hunter", Quests.claim("side_hunter"))
	_check("hunter reward", Progress.embers() > before)
	enemy.queue_free()
	await get_tree().process_frame


func _test_villagers() -> void:
	_check("accept villagers", Quests.accept("side_save_villagers"))
	for i in 3:
		EventBus.villager_rescued.emit(i + 1)
	await get_tree().process_frame
	_check("villagers completed", Quests.status("side_save_villagers") == "completed")


func _test_charge() -> void:
	Game.selected_mission_id = "catacombs"
	_check("accept artifact", Quests.accept("side_artifact"))
	EventBus.artifact_charge.emit(60, 100, "Артефакт")
	await get_tree().process_frame
	_check("artifact counter", Quests.counter("side_artifact") == 60)
	EventBus.artifact_charge.emit(100, 100, "Артефакт")
	await get_tree().process_frame
	_check("artifact completed", Quests.status("side_artifact") == "completed")


func _test_main() -> void:
	Game.selected_mission_id = "prologue"
	EventBus.match_ended.emit(0)
	await get_tree().process_frame
	_check("main completed", Quests.status("main_prologue") == "completed")


func _test_ui() -> void:
	var ui := QuestJournalUI.new()
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("quest ui list", ui._list != null)
	_check("quest ui details", ui._title != null)
	ui._switch_tab("completed")
	await get_tree().process_frame
	_check("quest ui completed tab", ui._list.get_child_count() >= 3)
	ui.queue_free()
	await get_tree().process_frame
