extends Node
## Состояние матча. Автолоад: Game.

enum State { PREP, RUNNING, ENDED }

var state: State = State.PREP
var match_time := 0.0
var winner_team := -1
var continue_from_save := false
## Игрок только что начал новую игру и проходит вводное обучение.
var new_game_intro := false
## Обучение завершено: следующие экраны ведут в хаб, а не в меню.
var after_tutorial := false
var selected_hero_id := "kenta"
var selected_mission_id := "prologue"
var net_mode := "solo"
var net_seed := 1
var net_epoch := 0
var choice_pending := false
var modifier: Dictionary = {}
var skin_index := 0
var quest_mission := ""
var host_hero := "kenta"
var client_hero := "rin"
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	if OS.get_environment("CONTINUE") == "1":
		continue_from_save = true
	var mission := OS.get_environment("MISSION")
	if mission != "":
		selected_mission_id = mission
	var hero := OS.get_environment("HERO")
	if hero != "":
		selected_hero_id = hero
	skin_index = Progress.skin_index(selected_hero_id)
	var skin := OS.get_environment("SKIN")
	if skin != "" and skin.is_valid_int():
		skin_index = clampi(int(skin), 0, Catalog.skin_count() - 1)


func _process(delta: float) -> void:
	if state == State.RUNNING:
		match_time += delta


func start_match(seed := 0) -> void:
	state = State.RUNNING
	match_time = 0.0
	winner_team = -1
	net_seed = seed if seed != 0 else 1
	rng.seed = net_seed
	choice_pending = false


func end_match(team: int) -> void:
	if state == State.ENDED:
		return
	state = State.ENDED
	winner_team = team
	EventBus.match_ended.emit(team)
