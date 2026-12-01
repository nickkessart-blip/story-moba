extends Node3D
## QA waypoint'ов в лагере: "!" над готовым к сдаче, "◆" над отслеживаемым.

var fails := 0


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Progress.data["missions"] = {}
	Quests.clear_all()
	Quests.complete("main_prologue")
	Quests.accept("main_tutorial")
	Quests.track("main_tutorial")

	var hub = load("res://scenes/world/hub.tscn").instantiate()
	add_child(hub)
	await get_tree().process_frame
	await get_tree().process_frame

	var claimable: Label3D = null
	var tracked: Label3D = null
	for pylon in hub._pylons:
		if String(pylon["id"]) == "prologue":
			claimable = pylon.get("marker")
		elif String(pylon["id"]) == "tutorial":
			tracked = pylon.get("marker")
	_check("claim marker exists", claimable != null and claimable.visible and claimable.text == "!")
	_check("tracked marker exists", tracked != null and tracked.visible and tracked.text == "◆")
	_check("gate marker hidden", hub._gate_marker == null or not hub._gate_marker.visible)

	print("QA_QUEST_WAYPOINT %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)
