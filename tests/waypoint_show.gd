extends Node3D
## Витрина waypoint'ов в лагере: "!" над готовым к сдаче, "◆" над активным.


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Progress.data["missions"] = {}
	Quests.clear_all()
	Quests.complete("main_prologue")
	Quests.accept("main_tutorial")
	Quests.track("main_tutorial")
	add_child(load("res://scenes/world/hub.tscn").instantiate())
