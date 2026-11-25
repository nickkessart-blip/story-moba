extends Node
## Состояние матча. Автолоад: Game.

enum State { PREP, RUNNING, ENDED }

var state: State = State.PREP
var match_time := 0.0
var winner_team := -1
var continue_from_save := false
var selected_hero_id := "atlas"
var selected_mission_id := "prologue"


func _ready() -> void:
	if OS.get_environment("CONTINUE") == "1":
		continue_from_save = true
	var mission := OS.get_environment("MISSION")
	if mission != "":
		selected_mission_id = mission


func _process(delta: float) -> void:
	if state == State.RUNNING:
		match_time += delta


func start_match() -> void:
	state = State.RUNNING
	match_time = 0.0
	winner_team = -1


func end_match(team: int) -> void:
	if state == State.ENDED:
		return
	state = State.ENDED
	winner_team = team
	EventBus.match_ended.emit(team)
