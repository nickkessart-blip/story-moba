extends Node3D
## QA интерактивной карты миссий: 13 узлов, выбор, детали, запуск.

var fails := 0


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	var ui := MissionSelectUI.new()
	ui.launch_on_select = false
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame

	_check("map node count", ui._map.get_child_count() == Catalog.mission_list().size())
	_check("map focused", ui._focused == Game.selected_mission_id)
	_check("detail title", ui._detail_title.text == Catalog.mission_title(ui._focused))

	var closed := [false]
	ui.closed.connect(func() -> void: closed[0] = true)
	ui._focus("citadel")
	_check("focus citadel", ui._focused == "citadel")
	_check("detail citadel", ui._detail_title.text == Catalog.mission_title("citadel"))
	_check("detail icon", ui._detail_icon.texture != null)
	ui._select("citadel")
	await get_tree().process_frame
	_check("selected citadel", Game.selected_mission_id == "citadel")
	_check("closed signal", closed[0])

	print("QA_MAP %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)
