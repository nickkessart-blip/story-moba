extends Node3D
## QA постоянной прогрессии: профиль героя, спавн с сохранённым уровнем,
## таланты, запись уровня/очков и экран персонажа.

var fails := 0


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	_test_migration()
	_check("profile v3", int(Progress.data.get("version", 0)) == Progress.VERSION)
	_check("heroes section", Progress.data.get("heroes") is Dictionary)
	_reset_hero("kenta")

	await _test_fresh_spawn()
	await _test_saved_spawn()
	await _test_xp_and_talents()
	var ui_hero := await _spawn_hero("kenta", true)
	await _test_ui(ui_hero)

	print("QA_PROGRESSION %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


## v2 -> v3: старые скины/миссии/угли сохраняются, появляется секция heroes.
func _test_migration() -> void:
	var saved := Progress.data.duplicate(true)
	Progress.data = {
		"version": 2, "skins": {"kenta": 2},
		"missions": {"prologue": {"result": "victory"}},
		"embers": 7, "unlocked": {"kenta": 2}, "inventory": {},
	}
	Progress._migrate()
	_check("migrate version", int(Progress.data.get("version", 0)) == Progress.VERSION)
	_check("migrate keeps skin", int(Progress.data.get("skins", {}).get("kenta", -1)) == 2)
	_check("migrate keeps embers", int(Progress.data.get("embers", 0)) == 7)
	_check("migrate adds heroes", Progress.data.get("heroes") is Dictionary)
	Progress.data = saved


func _reset_hero(hero_id: String) -> void:
	var st := Progress.hero_state(hero_id)
	st["level"] = 1
	st["xp"] = 0.0
	st["points"] = 0
	st["talents"] = {"power": 0, "guard": 0, "focus": 0}


func _spawn_hero(hero_id: String, local: bool) -> Hero:
	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id(hero_id)
	hero.team = 0
	hero.is_player = true
	hero.is_local = local
	add_child(hero)
	hero.global_position = Vector3(0.0, 0.0, 0.0)
	await get_tree().process_frame
	return hero


func _test_fresh_spawn() -> void:
	var hero := await _spawn_hero("kenta", true)
	_check("fresh level 1", hero.level == 1)
	_check("fresh no points", hero.skill_points == 0)
	_check("fresh no talents", int(hero.skill_counts.get("power", 0)) == 0)
	_check("fresh xp threshold", is_equal_approx(hero.xp_to_next, 60.0))
	hero.queue_free()
	await get_tree().process_frame


func _test_saved_spawn() -> void:
	var st := Progress.hero_state("kenta")
	st["level"] = 5
	st["xp"] = 30.0
	st["points"] = 2
	st["talents"] = {"power": 2, "guard": 1, "focus": 0}

	var hero := await _spawn_hero("kenta", true)
	_check("saved level", hero.level == 5)
	_check("saved xp", is_equal_approx(hero.xp, 30.0))
	_check("saved threshold", is_equal_approx(hero.xp_to_next, 140.0))
	_check("saved points", hero.skill_points == 2)
	_check("saved power", int(hero.skill_counts.get("power", 0)) == 2)
	_check("saved guard", int(hero.skill_counts.get("guard", 0)) == 1)
	_check("saved hp bonus", hero.max_hp > hero.hero_def.max_hp + 1.0)
	_check("saved full hp", is_equal_approx(hero.hp, hero.max_hp))
	_check("saved damage bonus", hero.ability_power() > 1.2)

	var remote := await _spawn_hero("kenta", false)
	_check("remote stays level 1", remote.level == 1)

	hero.queue_free()
	remote.queue_free()
	await get_tree().process_frame


func _test_xp_and_talents() -> void:
	var hero := await _spawn_hero("kenta", true)
	var points := hero.skill_points
	hero.gain_xp(hero.xp_to_next)
	await get_tree().process_frame
	_check("level up", hero.level == 6)
	_check("level point", hero.skill_points == points + 1)

	var stored := Progress.hero_state("kenta")
	_check("persist level", int(stored.get("level", 0)) == 6)
	_check("persist points", int(stored.get("points", 0)) == points + 1)

	_check("spend talent", hero.apply_skill("focus"))
	_check("talent count", int(hero.skill_counts.get("focus", 0)) == 1)
	_check("talent point spent", hero.skill_points == points)
	_check("persist talent", int((stored.get("talents", {}) as Dictionary).get("focus", 0)) == 1)
	_check("persist spent point", int(stored.get("points", 0)) == points)
	_check("cooldown improved", hero.skill_cooldown < 1.0)

	# Диск в QA-прогоне read-only, поэтому проверяем сам JSON-профиль.
	var parsed = JSON.parse_string(JSON.stringify(Progress.data))
	var parsed_hero: Dictionary = parsed["heroes"]["kenta"]
	_check("json level", int(parsed_hero.get("level", 0)) == 6)
	_check("json talent", int((parsed_hero.get("talents", {}) as Dictionary).get("focus", 0)) == 1)

	var again := await _spawn_hero("kenta", true)
	_check("reload level", again.level == 6)
	_check("reload talent", int(again.skill_counts.get("focus", 0)) == 1)
	_check("reload points", again.skill_points == points)

	hero.queue_free()
	again.queue_free()
	await get_tree().process_frame


func _test_ui(hero: Hero) -> void:
	var script: GDScript = load("res://scripts/ui/character_ui.gd") as GDScript
	_check("ui script compiles", script != null and script.can_instantiate())
	if script == null or not script.can_instantiate():
		hero.queue_free()
		return
	var ui: CharacterUI = script.new()
	ui.hero = hero
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("ui name", ui._name_label != null and ui._name_label.text != "")
	_check("ui xp bar", ui._xp_bar != null)
	_check("ui talent branches", ui._buttons.size() == 3)
	_check("ui equip slots", ui._equip_box.get_child_count() >= 3)
	_check("ui points", ui._points_label != null and ui._points_label.text.contains("Очков"))
	var before := int(hero.skill_counts.get("power", 0))
	ui._pick("power")
	await get_tree().process_frame
	_check("ui spends point", int(hero.skill_counts.get("power", 0)) == before + 1)
	ui.queue_free()
	hero.queue_free()
	await get_tree().process_frame
