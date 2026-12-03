extends Node3D
## Точка входа: арена, герои, башни, авторский энкаунтер, HUD.

var player: Hero
var player2: Hero
var enemy: Hero
var hud: Hud
var pause_menu: PauseMenu
var camera: CameraRig
var encounter: EncounterRunner
var enemy_outer: Tower
var enemy_inner: Tower
var start_stage := 0
static var _gear_probe_epoch := -1


func _ready() -> void:
	if Game.net_mode != "solo":
		# В сети никогда не наследуем паузу от интро/диалога предыдущей сцены.
		get_tree().paused = false
	Net.reset_ids()
	_build_environment()
	_warmup()
	_spawn_heroes()
	_spawn_towers()
	_load_checkpoint()
	EventBus.encounter_stage.connect(_on_stage_checkpoint)
	EventBus.encounter_finished.connect(_on_encounter_done)
	EventBus.unit_died.connect(_on_unit_grant_xp)
	EventBus.hero_leveled.connect(_on_hero_leveled)
	EventBus.match_ended.connect(_on_match_ended_progress)
	EventBus.stage_reward.connect(_on_stage_reward)
	Net.action_received.connect(_on_net_action)
	Net.peer_left.connect(_on_peer_left)
	Net.gear_dropped.connect(_on_gear_dropped)
	_spawn_encounter()
	_build_hud()
	Net.mark_in_game()
	Game.start_match(Game.net_seed)
	Game.modifier = Catalog.random_modifier()
	Quests.auto_accept_for_mission(Game.selected_mission_id)
	if Game.net_mode == "solo":
		player.apply_modifier(Game.modifier)
		hud.set_modifier(str(Game.modifier.get("title", "")))
	Music.play_mission(Game.selected_mission_id)
	Ambience.play_arena()
	Telemetry.begin(Game.selected_mission_id, Game.selected_hero_id)
	Telemetry.event("start", {"mission": Game.selected_mission_id, "hero": Game.selected_hero_id})
	if OS.get_environment("FORCE_END") != "":
		_force_end()

	var bench := OS.get_environment("BENCH_UNITS")
	if bench != "":
		player.global_position = Vector3.ZERO
		player.max_hp = 1000000.0
		player.hp = 1000000.0
		_spawn_bench_units(int(bench))
		encounter.start(0)
		return

	if Game.net_mode == "client":
		pass
	elif Game.net_mode != "solo":
		encounter.start(start_stage)
	elif DisplayServer.get_name().to_lower() == "headless":
		encounter.start(start_stage)
	elif OS.get_environment("NO_INTRO") == "1":
		encounter.start(start_stage)
	elif Game.continue_from_save and start_stage > 0:
		encounter.start(start_stage)
	else:
		_play_intro_then_start()

	if OS.get_environment("COOP_GEAR_TEST") == "1" and Game.net_mode == "host":
		_coop_gear_probe.call_deferred()

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		_capture_frame(capture)

	var show_ui := OS.get_environment("SHOW_UI")
	if show_ui == "skills":
		_open_skills.call_deferred()
	elif show_ui == "talents":
		_open_skills.call_deferred()
	elif show_ui == "character":
		_open_character.call_deferred()
	elif show_ui == "pause" and pause_menu != null:
		pause_menu.open.call_deferred()
	elif show_ui == "settings":
		add_child.call_deferred(SettingsUI.new())
	elif show_ui == "shop":
		add_child.call_deferred(SkinShopUI.new())
	elif show_ui == "missions":
		add_child.call_deferred(MissionSelectUI.new())


func _capture_frame(path: String) -> void:
	var delay := 3.0
	var raw := OS.get_environment("CAPTURE_DELAY")
	if raw != "" and raw.is_valid_float():
		delay = maxf(raw.to_float(), 0.05)
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("CAPTURE %s" % path)
	if OS.get_environment("CAPTURE_KEEP") != "1":
		get_tree().quit()


## QA-хук: досрочно завершить матч победой (для скриншота итогового экрана).
func _force_end() -> void:
	var delay := 1.0
	var raw := OS.get_environment("FORCE_END")
	if raw.is_valid_float():
		delay = maxf(raw.to_float(), 0.1)
	await get_tree().create_timer(delay).timeout
	if Game.state == Game.State.RUNNING:
		Game.end_match(0)


## Арена: процедурное небо/туман, камень, дорожки, стены, факелы и пропы.
## Для «Затонувших катакомб» — отдельный тёмный профиль и DungeonBuilder;
## остальные миссии идут по старому пути без изменений.
func _build_environment() -> void:
	var arena := get_node_or_null("Arena")
	if arena == null:
		return
	var mission := Game.selected_mission_id
	var profile := "catacombs" if mission == "catacombs" else "arena"
	if mission == "sunken_cave":
		profile = "cave"
	elif mission == "ash_village":
		profile = "village"
	elif mission == "citadel":
		profile = "citadel"
	var world_env := arena.get_node_or_null("WorldEnvironment") as WorldEnvironment
	EnvKit.apply_environment(world_env, profile)
	EnvKit.apply_lights(self, profile)
	EnvKit.apply_base_style(arena, profile)
	if mission == "catacombs":
		DungeonBuilder.build(self)
	elif mission == "sunken_cave":
		CaveBuilder.build(self)
	elif mission == "ash_village":
		VillageBuilder.build(self)
	elif mission == "citadel":
		CitadelBuilder.build(self)
	else:
		EnvKit.build_arena_decor(self, mission)


func _warmup() -> void:
	# Компиляция шейдеров колец/снарядов на первом касте — главный источник фризов.
	# Создаём по одному экземпляру за экраном и удаляем через два кадра.
	var ring := Fx.ring_node(1.0, Color(1.0, 1.0, 1.0, 0.4))
	add_child(ring)
	ring.global_position = Vector3(0.0, -60.0, 0.0)

	var p := Projectile.new()
	p.direction = Vector3.ZERO
	add_child(p)
	p.global_position = Vector3(0.0, -60.0, 0.0)

	await get_tree().process_frame
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if not is_inside_tree():
		return
	ring.queue_free()
	p.queue_free()


func _spawn_heroes() -> void:
	var host_id: String = Game.host_hero if Game.net_mode != "solo" else Game.selected_hero_id
	player = Hero.new()
	player.hero_def = Catalog.hero_by_id(host_id)
	player.team = 0
	player.is_player = true
	player.is_local = Game.net_mode != "client"
	player.net_owner = "host"
	player.spawn_point = Vector3(-12.0, 0.0, 0.0)
	add_child(player)
	player.global_position = player.spawn_point
	if Game.net_mode != "client":
		Inventory.apply_to(player)

	if Game.net_mode != "solo":
		player2 = Hero.new()
		player2.hero_def = Catalog.hero_by_id(Game.client_hero)
		player2.team = 0
		player2.is_player = true
		player2.is_local = Game.net_mode == "client"
		player2.net_owner = "client"
		player2.spawn_point = Vector3(-15.0, 0.0, 0.0)
		add_child(player2)
		player2.global_position = player2.spawn_point
		if Game.net_mode == "client":
			Inventory.apply_to(player2)

	enemy = Hero.new()
	enemy.hero_def = Catalog.hero_by_id("kenta")
	enemy.team = 1
	enemy.is_player = false
	enemy.spawn_point = Vector3(15.0, 0.0, 0.0)
	add_child(enemy)
	enemy.global_position = enemy.spawn_point

	camera = CameraRig.new()
	camera.target = player2 if Game.net_mode == "client" else player
	# Деревня под пеплом — outdoor-локация: чуть выше и дальше, чтобы читались дома.
	if Game.selected_mission_id == "ash_village":
		camera.offset = Vector3(0.0, 11.5, 13.0)
		camera.pitch = -38.0
	# Павшая цитадель — тоже outdoor: выше и дальше, чтобы читались стены и храм.
	elif Game.selected_mission_id == "citadel":
		camera.offset = Vector3(0.0, 14.5, 15.5)
		camera.pitch = -43.0
	add_child(camera)


func _spawn_towers() -> void:
	# Башни нужны любой миссии, где есть стадия TOWER (пролог, осада), а не
	# только прологу — иначе финальный этап закрывался мгновенно.
	var enc := Catalog.mission_by_id(Game.selected_mission_id)
	if enc == null:
		return
	var has_tower := false
	for s in enc.stages:
		if s.kind == EncounterStage.Kind.TOWER:
			has_tower = true
			break
	if not has_tower:
		return
	enemy_outer = _spawn_tower(10.0, 1)
	enemy_outer.invulnerable = true
	enemy_inner = _spawn_tower(16.0, 1)
	enemy_inner.invulnerable = true
	print("TOWERS mission=%s spawned=2" % Game.selected_mission_id)


func _spawn_tower(x: float, team: int) -> Tower:
	var t := Tower.new()
	t.team = team
	t.body_color = Color(0.3, 0.6, 1.0) if team == 0 else Color(1.0, 0.35, 0.3)
	add_child(t)
	t.global_position = Vector3(x, 0.0, 0.0)
	return t


func _spawn_encounter() -> void:
	encounter = EncounterRunner.new()
	encounter.encounter = Catalog.mission_by_id(Game.selected_mission_id)
	encounter.towers = [enemy_outer, enemy_inner]
	add_child(encounter)


func _play_intro_then_start() -> void:
	var dlg := DialogueUI.new()
	add_child(dlg)
	hud.visible = false
	get_tree().paused = true
	dlg.finished.connect(func() -> void:
		get_tree().paused = false
		hud.visible = true
		if encounter != null:
			encounter.start(0)
	)
	dlg.play(Catalog.dialogue_intro(Game.selected_mission_id))


func _load_checkpoint() -> void:
	if Game.net_mode != "solo":
		return
	if not Game.continue_from_save:
		return
	var data := SaveGame.read()
	if data.is_empty():
		Game.continue_from_save = false
		return

	var saved_mission := str(data.get("mission", ""))
	if saved_mission != "" and saved_mission != Game.selected_mission_id:
		# Продолжение относится к другой миссии — не подменяем выбор хаба.
		Game.continue_from_save = false
		start_stage = 0
		return

	Game.selected_mission_id = str(data.get("mission", Game.selected_mission_id))
	start_stage = clampi(int(data.get("stage", 0)), 0, 3)
	var pos := player.spawn_point
	var raw = data.get("player_pos", [])
	if typeof(raw) == TYPE_ARRAY:
		var arr: Array = raw
		if arr.size() == 2:
			pos = Vector3(float(arr[0]), 0.0, float(arr[1]))

	player.restore_state(pos, float(data.get("hp", player.max_hp)), float(data.get("mana", player.max_mana)))


func _on_stage_checkpoint(index: int, _total: int, title: String) -> void:
	if index > 0:
		player.gain_xp(80.0)
	_save_local_hero_meta()
	Telemetry.event("stage", {"index": index, "title": title})
	Telemetry.flush("running")
	if Game.net_mode == "client":
		return
	SaveGame.write({
		"stage": index,
		"mission": Game.selected_mission_id,
		"hero": Game.selected_hero_id,
		"player_pos": [player.global_position.x, player.global_position.z],
		"hp": player.hp,
		"mana": player.mana,
		"title": title,
	})


func _on_encounter_done() -> void:
	Telemetry.event("victory", {})
	Telemetry.finish("victory")
	if Game.net_mode != "client":
		SaveGame.clear()
	Game.continue_from_save = false


## Опыт в радиусе, а не за последний удар: добивают союзные крипы — герой всё равно растёт.
func _on_unit_grant_xp(unit: Node, _killer: Node) -> void:
	if not (unit is Unit):
		return
	var dead := unit as Unit
	if dead == player:
		Telemetry.event("player_death", {})
	if dead.xp_reward <= 0.0:
		return
	var kind := "unit"
	if dead is Boss:
		kind = "boss"
	elif dead is Minion:
		kind = "minion"
	elif dead is Tower:
		kind = "tower"
	elif dead is Hero:
		kind = "hero"
	Telemetry.event("kill", {"unit": kind, "team": dead.team, "xp": dead.xp_reward, "enemy": dead.team != player.team})
	for h in [player, player2, enemy]:
		if h != null and is_instance_valid(h) and h.alive and h.team != dead.team:
			if h.global_position.distance_to(dead.global_position) <= 18.0:
				h.gain_xp(dead.xp_reward)


func _on_hero_leveled(hero: Node, level: int) -> void:
	Telemetry.event("level", {"level": level, "player": hero == player})


func _on_net_action(sender: int, action: String, data: Array) -> void:
	var hero: Hero = player if sender == 1 else player2
	if hero == null or not is_instance_valid(hero):
		return
	var ok := hero.apply_net_action(action, data)
	if action == "cast" and data.size() >= 3:
		var idx := int(data[0])
		var cd := 0.0
		if idx >= 0 and idx < hero.abilities.size():
			cd = hero.abilities[idx].cooldown_left
		Net.send_cast_result(sender, int(data[2]), ok, hero.mana, idx, cd)


## Клиент получает личную копию дропа с босса/элиты; подбирает только свой герой.
func _on_gear_dropped(pos: Vector3, inst: Dictionary) -> void:
	var gear := ItemPickup.new()
	gear.instance = inst
	add_child(gear)
	gear.global_position = pos + Vector3(0.0, 0.3, 0.0)
	if OS.get_environment("COOP_GEAR_TEST") == "1":
		print("GEAR_TEST client received id=%s rarity=%d affixes=%d" % [
			String(inst.get("id", "")), int(inst.get("rarity", 0)),
			(inst.get("affixes", []) as Array).size(),
		])


## QA-хук: хост бросает предмет в коопе, клиент должен получить свою копию.
func _coop_gear_probe() -> void:
	var epoch := Game.net_epoch
	if _gear_probe_epoch == epoch:
		return
	var delay := 5.0
	var raw := OS.get_environment("COOP_GEAR_DELAY")
	if raw.is_valid_float():
		delay = maxf(raw.to_float(), 0.1)
	if not is_inside_tree():
		return
	await get_tree().create_timer(delay).timeout
	# Хост перезагружает main при входе клиента: старый инстанс молча выходит.
	if not is_inside_tree() or Game.net_epoch != epoch:
		return
	if Game.state != Game.State.RUNNING or player == null or not is_instance_valid(player):
		print("GEAR_TEST host skipped")
		return
	_gear_probe_epoch = epoch
	var inst := Catalog.random_gear_instance(100.0)
	var gear := ItemPickup.new()
	gear.instance = inst
	add_child(gear)
	gear.global_position = player.global_position + Vector3(2.0, 0.3, 0.0)
	Net.broadcast_gear_drop(gear.global_position, inst)
	print("GEAR_TEST host broadcast id=%s rarity=%d affixes=%d" % [
		String(inst.get("id", "")), int(inst.get("rarity", 0)),
		(inst.get("affixes", []) as Array).size(),
	])


func _on_peer_left(_id: int) -> void:
	if Game.net_mode == "host" and player2 != null:
		# Клиент ушёл: убираем его героя из группы и снимков HUD до free,
		# иначе овертипы успевают прочитать освобождённый instance.
		if hud != null:
			var hud_model := hud.get_node_or_null("HudModel")
			if hud_model != null and hud_model.has_method("forget"):
				hud_model.call("forget", player2.net_id)
		player2.remove_from_group("units")
		player2.queue_free()
		player2 = null


func _open_skills() -> void:
	get_tree().paused = true
	var ui
	if player != null and player.hero_def != null and not Catalog.talents_for(String(player.hero_def.id)).is_empty():
		ui = TalentUI.new()
	else:
		ui = SkillTreeUI.new()
	ui.hero = player
	add_child(ui)
	ui.closed.connect(func() -> void:
		get_tree().paused = false
	)


func _open_character() -> void:
	get_tree().paused = true
	var ui := CharacterUI.new()
	ui.hero = player
	add_child(ui)
	ui.closed.connect(func() -> void:
		get_tree().paused = false
	)
	ui.talents_requested.connect(func() -> void:
		_open_talents.call_deferred()
	)


func _open_talents() -> void:
	_open_skills()


func _open_inventory() -> void:
	if get_tree().paused:
		return
	var solo := Game.net_mode == "solo"
	if solo:
		get_tree().paused = true
	var ui := InventoryUI.new()
	ui.hero = player2 if Game.net_mode == "client" else player
	ui.allow_stash = false
	ui.allow_vendor = false
	add_child(ui)
	ui.closed.connect(func() -> void:
		if solo:
			get_tree().paused = false
	)


func _open_journal() -> void:
	if get_tree().paused:
		return
	var solo := Game.net_mode == "solo"
	if solo:
		get_tree().paused = true
	var ui := QuestJournalUI.new()
	add_child(ui)
	ui.closed.connect(func() -> void:
		if solo:
			get_tree().paused = false
	)


func _on_stage_reward(_index: int) -> void:
	if Game.net_mode != "solo" or player == null:
		return
	if DisplayServer.get_name().to_lower() == "headless":
		var pool := Catalog.relic_pool()
		player.apply_relic(pool[0])
		return
	Game.choice_pending = true
	get_tree().paused = true
	var ui := RelicChoiceUI.new()
	add_child(ui)
	ui.chosen.connect(func(relic: RelicDef) -> void:
		player.apply_relic(relic)
		Game.choice_pending = false
		get_tree().paused = false
	)


func _on_match_ended_progress(winner: int) -> void:
	if winner == 0 and Game.selected_mission_id == Game.quest_mission:
		Game.quest_mission = ""
	if winner == 0 and Game.selected_mission_id == "tutorial":
		# Вводное обучение закрыто: экран итога и Enter ведут в лагерь.
		Game.new_game_intro = false
		Game.after_tutorial = true
	if winner == 0:
		Progress.add_embers(Catalog.mission_ember_reward(Game.selected_mission_id, player.level))
	_save_local_hero_meta()
	Progress.record(
		Game.selected_mission_id,
		"victory" if winner == 0 else "defeat",
		Game.match_time,
		player.level if player != null else 1,
		Game.selected_hero_id
	)


## Уровень/XP/очки/таланты пишутся в профиль на этапе, в конце матча и при выходе.
func _save_local_hero_meta() -> void:
	var local: Hero = player2 if Game.net_mode == "client" else player
	if local != null and is_instance_valid(local) and local.is_local:
		local.save_meta()


func _build_hud() -> void:
	hud = Hud.new()
	hud.player = player2 if Game.net_mode == "client" else player
	add_child(hud)
	add_child(DebugOverlay.new())
	pause_menu = PauseMenu.new()
	add_child(pause_menu)


func _spawn_bench_units(count: int) -> void:
	for i in count:
		var m := Minion.new()
		m.team = i % 2
		m.body_color = Color(0.35, 0.58, 1.0) if m.team == 0 else Color(1.0, 0.4, 0.33)
		m.path = [Vector3.ZERO]
		add_child(m)
		var angle := TAU * float(i) / maxf(float(count), 1.0)
		var radius := 3.5 + float(i % 5) * 1.1
		m.global_position = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
		m.max_hp = 100000.0
		m.hp = 100000.0


func _exit_tree() -> void:
	_save_local_hero_meta()
	AimCursor.reset()
	MatLib.clear_cache()
	Fx.clear_cache()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_I:
		if Game.state == Game.State.RUNNING and not get_tree().paused:
			_open_inventory()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_J:
		if Game.state == Game.State.RUNNING and not get_tree().paused:
			_open_journal()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_T:
		if Game.state == Game.State.RUNNING and Game.net_mode == "solo" and not get_tree().paused:
			_open_skills()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_C:
		if Game.state == Game.State.RUNNING and Game.net_mode == "solo" and not get_tree().paused:
			_open_character()
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ENTER:
		if Game.state == Game.State.ENDED:
			if Game.net_mode == "solo":
				if Game.selected_mission_id == "tutorial":
					Game.new_game_intro = false
					if Game.winner_team == 0:
						Game.after_tutorial = true
				get_tree().change_scene_to_file("res://scenes/world/hub.tscn")
			else:
				Net.leave()
				get_tree().change_scene_to_file("res://menu.tscn")
