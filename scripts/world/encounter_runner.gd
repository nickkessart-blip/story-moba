class_name EncounterRunner
extends Node3D
## Проигрывает миссию: этапы SPAWNS (зачистка), HOLD (удержание), TOWER (гейт).

signal stage_cleared

var encounter: EncounterDef
var towers: Array[Tower] = []

var _remaining := 0
var _marker: MeshInstance3D
## Stage guard: у каждого юнита — encounter_id/stage_id, чтобы поздняя смерть
## не закрывала следующий этап и не уводила счётчик в минус.
var _encounter_id := 0
var _stage_id := 0
static var _next_encounter_id := 0
var _qa_auto := false
var _artifact := 0
var _artifact_target := 100
var _artifact_active := false
var _artifact_cache_spawned := false
var _artifact_cache: LootChest
var _artifact_label := "Артефакт"
var _artifact_cache_pos := Vector3(-5.6, 0.075, 3.2)


func _ready() -> void:
	_next_encounter_id += 1
	_encounter_id = _next_encounter_id
	_qa_auto = OS.get_environment("QA_AUTO") == "1"
	_configure_artifact()
	if _artifact_active:
		EventBus.artifact_charge.emit(0, _artifact_target, _artifact_label)


## Второстепенная цель есть у трёх подземелий/локаций, но называется по-своему.
func _configure_artifact() -> void:
	_artifact_active = false
	_artifact_label = "Артефакт"
	_artifact_cache_pos = Vector3(-5.6, 0.075, 3.2)
	if encounter == null:
		return
	match String(encounter.mission_id):
		"catacombs":
			_artifact_active = true
		"sunken_cave":
			_artifact_active = true
			_artifact_label = "Души"
			_artifact_cache_pos = Vector3(5.4, 0.09, 3.0)
		"ash_village":
			_artifact_active = true
			_artifact_label = "Пепел"
			_artifact_cache_pos = Vector3(-2.4, 0.075, 2.6)
		"citadel":
			_artifact_active = true
			_artifact_label = "Печати"
			# У юго-западной стены, вне коллизий домов и зубцов.
			_artifact_cache_pos = Vector3(-17.6, 0.075, 7.6)


func start(from_stage := 0) -> void:
	if encounter == null:
		return
	_configure_artifact()
	if Game.net_mode == "client":
		return
	await get_tree().create_timer(1.0).timeout

	for i in range(clampi(from_stage, 0, encounter.stages.size() - 1), encounter.stages.size()):
		if not is_inside_tree():
			return
		var stage := encounter.stages[i]
		_stage_id += 1
		_remaining = 0
		EventBus.encounter_stage.emit(i, encounter.stages.size(), stage.title)
		if stage.hint != "":
			EventBus.encounter_hint.emit(stage.hint)
		Net.broadcast_stage(i, encounter.stages.size(), stage.title, stage.hint)
		_set_marker(stage)
		print("ENCOUNTER %d/%d: %s" % [i + 1, encounter.stages.size(), stage.title])

		if stage.delay > 0.0:
			await get_tree().create_timer(stage.delay).timeout
		if not is_inside_tree():
			return

		match stage.kind:
			EncounterStage.Kind.TOWER:
				await _run_towers()
			EncounterStage.Kind.HOLD:
				await _run_hold(stage)
			EncounterStage.Kind.ESCORT:
				await _run_escort(stage)
			_:
				await _run_spawns(stage)

		if i < encounter.stages.size() - 1:
			EventBus.stage_reward.emit(i)
			while Game.choice_pending and is_inside_tree():
				await get_tree().process_frame

	# Сундук за боссом: даём время дойти и открыть по F; иначе — авто-фолбэк.
	var has_loot := encounter.mission_id in ["catacombs", "sunken_cave", "ash_village", "citadel"]
	if has_loot:
		await _loot_grace()

	EventBus.encounter_finished.emit()
	print("ENCOUNTER finished")
	_clear_marker()
	Net.broadcast_finish(0)
	Game.end_match(0)


## Пауза после хранителя: 15 секунд на сундук. QA_AUTO открывает сразу,
## чтобы alpha-check не ждал; если игрок не успел — сундук открывается сам.
func _loot_grace() -> void:
	var chest = get_tree().get_first_node_in_group("loot_chest")
	if chest == null:
		return
	if _qa_auto:
		if not chest.opened:
			chest._open()
		return
	var elapsed := 0.0
	while is_inside_tree() and is_instance_valid(chest) and not chest.opened and elapsed < 15.0:
		await get_tree().create_timer(0.25).timeout
		elapsed += 0.25
	if is_instance_valid(chest) and not chest.opened and chest.unlocked:
		chest._open()


func _set_marker(stage: EncounterStage) -> void:
	_clear_marker()
	var point = null
	if stage.kind == EncounterStage.Kind.TOWER:
		for t in towers:
			if t != null and t.alive:
				point = t.global_position
				break
	elif stage.kind == EncounterStage.Kind.ESCORT and not stage.escort_path.is_empty():
		point = stage.escort_path[stage.escort_path.size() - 1]
	elif not stage.spawns.is_empty():
		point = stage.spawns[0].at
	if point == null:
		return
	_marker = Fx.ring_node(1.6, Color(0.85, 0.7, 0.3, 0.45))
	add_child(_marker)
	_marker.global_position = point + Vector3(0.0, 0.04, 0.0)


func _clear_marker() -> void:
	if _marker != null and is_instance_valid(_marker):
		_marker.queue_free()
	_marker = null


func _spawn_group(stage: EncounterStage) -> int:
	var count := 0
	for s in stage.spawns:
		for n in s.count:
			var u := _make(s)
			add_child(u)
			u.set_meta("encounter_id", _encounter_id)
			u.set_meta("stage_id", _stage_id)
			var offset := Vector3(Game.rng.randf_range(-s.spread, s.spread), 0.0, Game.rng.randf_range(-s.spread, s.spread))
			u.global_position = s.at + offset
			var tier := 1.0
			if u is Minion:
				tier = u.tier
			Net.broadcast_spawn(u.net_id, _kind_name(s.kind), s.team, u.global_position, tier)
			if u.team != 0:
				_remaining += 1
				u.died.connect(_on_died)
				if _qa_auto:
					_qa_kill_later(u, 0.3)
			count += 1
	return count


func _qa_kill_later(u: Unit, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(u) and u.alive:
		u.take_damage(999999.0, null)


func _run_spawns(stage: EncounterStage) -> void:
	_remaining = 0
	var count := _spawn_group(stage)
	if count == 0 or _remaining <= 0:
		return
	await stage_cleared


## Удержание: волны каждые wave_interval секунд, этап кончается по таймеру.
func _run_hold(stage: EncounterStage) -> void:
	var elapsed := 0.0
	var next_wave := 0.0
	var hold := stage.hold_seconds
	if _qa_auto:
		hold = minf(hold, 3.0)
	while elapsed < hold:
		if not is_inside_tree():
			return
		if next_wave <= 0.0:
			_spawn_group(stage)
			next_wave = maxf(stage.wave_interval, 2.0)
		await get_tree().create_timer(0.5).timeout
		elapsed += 0.5
		next_wave -= 0.5


func _on_died(u: Unit) -> void:
	# Поздняя смерть юнита прошлого этапа не должна закрывать текущий.
	if int(u.get_meta("encounter_id", -1)) != _encounter_id:
		return
	if int(u.get_meta("stage_id", -1)) != _stage_id:
		return
	_remaining -= 1
	if _artifact_active and u.team != 0:
		var gain := 10
		if u is DungeonMinion:
			match (u as DungeonMinion).kind:
				"vampire":
					gain = 25
				"keeper":
					gain = 40
				"ghost":
					gain = 12
				_:
					gain = 10
		_artifact = mini(_artifact + gain, _artifact_target)
		EventBus.artifact_charge.emit(_artifact, _artifact_target, _artifact_label)
		if _artifact >= _artifact_target and not _artifact_cache_spawned:
			_spawn_artifact_cache()
	# Элиты иногда роняют золото/зелье; босс — гарантированно.
	if u is DungeonMinion:
		var kind := (u as DungeonMinion).kind
		var chance := 0.0
		var drops := 0
		match kind:
			"keeper":
				drops = 3
			"vampire", "ghost":
				chance = 0.45
				drops = 1
		if drops > 0 and (chance <= 0.0 or Game.rng.randf() < chance):
			for i in drops:
				var ang := TAU * float(i) / float(drops) + Game.rng.randf_range(-0.4, 0.4)
				var pos: Vector3 = u.global_position + Vector3(cos(ang) * 0.7, 0.0, sin(ang) * 0.7)
				LootDrop.spawn(get_parent(), pos, "nugget" if i % 2 == 0 else "gold", Game.rng.randi_range(2, 5))
	if _remaining <= 0:
		stage_cleared.emit()


## Тайник за полный заряд артефакта: второй сундук, не связанный с боссом.
func _spawn_artifact_cache() -> void:
	_artifact_cache_spawned = true
	print("ARTIFACT_CACHE spawned at charge=%d" % _artifact)
	_artifact_cache = LootChest.new()
	_artifact_cache.name = "ArtifactCache"
	_artifact_cache.unlocked = true
	add_child(_artifact_cache)
	_artifact_cache.position = _artifact_cache_pos
	_artifact_cache._unlock()
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("toast"):
		hud.toast("%s заряжен: тайник открыт" % _artifact_label, 5.0)


## Финал осады: башни становятся уязвимыми и этап держится, пока жива
## хотя бы одна. Пустой/мёртвый список не должен мгновенно закрывать этап.
func _run_towers() -> void:
	for t in towers:
		if t != null and is_instance_valid(t):
			t.invulnerable = false
			if _qa_auto:
				_qa_kill_later(t, 0.4)
	if _alive_towers() <= 0:
		return
	while is_inside_tree() and _alive_towers() > 0:
		await get_tree().create_timer(0.2).timeout


func _alive_towers() -> int:
	var count := 0
	for t in towers:
		if t != null and is_instance_valid(t) and t.alive:
			count += 1
	return count


## Эскорт: союзный объект идёт по точкам, враги нападают волнами.
## Победа — прибытие, поражение — смерть объекта.
func _run_escort(stage: EncounterStage) -> void:
	var escort := EscortUnit.new()
	escort.team = 0
	escort.path = stage.escort_path
	add_child(escort)
	if not stage.escort_path.is_empty():
		escort.global_position = stage.escort_path[0]
	Net.broadcast_spawn(escort.net_id, "escort", 0, escort.global_position, 1.0)
	if _qa_auto and not escort.path.is_empty():
		escort.global_position = escort.path[escort.path.size() - 1]
		escort.path_index = escort.path.size()

	var next_ambush := 1.5
	while is_instance_valid(escort) and escort.path_index < escort.path.size():
		if not is_inside_tree():
			return
		if next_ambush <= 0.0:
			_spawn_group(stage)
			next_ambush = maxf(stage.ambush_interval, 3.0)
		await get_tree().create_timer(0.5).timeout
		next_ambush -= 0.5

	if is_instance_valid(escort) and escort.path_index >= escort.path.size():
		print("ESCORT arrived")
	else:
		print("ESCORT failed")
		Net.broadcast_finish(1)
		Game.end_match(1)


func _make(s: SpawnDef) -> Unit:
	return UnitFactory.make(_kind_name(s.kind), s.team, s.tier)


func _kind_name(kind: SpawnDef.Kind) -> String:
	match kind:
		SpawnDef.Kind.BOSS:
			return "boss"
		SpawnDef.Kind.ORACLE:
			return "oracle"
		SpawnDef.Kind.COLOSSUS:
			return "colossus"
		SpawnDef.Kind.DUMMY:
			return "dummy"
		SpawnDef.Kind.ELITE:
			return "elite"
		SpawnDef.Kind.SKELETON:
			return "skeleton"
		SpawnDef.Kind.ZOMBIE:
			return "zombie"
		SpawnDef.Kind.VAMPIRE:
			return "vampire"
		SpawnDef.Kind.KEEPER:
			return "keeper"
		SpawnDef.Kind.GHOST:
			return "ghost"
		_:
			return "minion"
