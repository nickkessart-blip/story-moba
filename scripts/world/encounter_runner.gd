class_name EncounterRunner
extends Node3D
## Проигрывает миссию: этапы SPAWNS (зачистка), HOLD (удержание), TOWER (гейт).

signal stage_cleared

var encounter: EncounterDef
var towers: Array[Tower] = []

var _remaining := 0


func start(from_stage := 0) -> void:
	if encounter == null:
		return
	await get_tree().create_timer(1.0).timeout

	for i in range(clampi(from_stage, 0, encounter.stages.size() - 1), encounter.stages.size()):
		if not is_inside_tree():
			return
		var stage := encounter.stages[i]
		EventBus.encounter_stage.emit(i, encounter.stages.size(), stage.title)
		if stage.hint != "":
			EventBus.encounter_hint.emit(stage.hint)
		print("ENCOUNTER %d/%d: %s" % [i + 1, encounter.stages.size(), stage.title])

		if stage.delay > 0.0:
			await get_tree().create_timer(stage.delay).timeout
		if not is_inside_tree():
			return

		match stage.kind:
			EncounterStage.Kind.TOWER:
				for t in towers:
					if t == null:
						continue
					t.invulnerable = false
					if t.alive:
						await t.died
			EncounterStage.Kind.HOLD:
				await _run_hold(stage)
			EncounterStage.Kind.ESCORT:
				await _run_escort(stage)
			_:
				await _run_spawns(stage)

	EventBus.encounter_finished.emit()
	print("ENCOUNTER finished")
	Game.end_match(0)


func _spawn_group(stage: EncounterStage) -> int:
	var count := 0
	for s in stage.spawns:
		for n in s.count:
			var u := _make(s)
			add_child(u)
			var offset := Vector3(Game.rng.randf_range(-s.spread, s.spread), 0.0, Game.rng.randf_range(-s.spread, s.spread))
			u.global_position = s.at + offset
			if u.team != 0:
				_remaining += 1
				u.died.connect(_on_died)
			count += 1
	return count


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
	while elapsed < stage.hold_seconds:
		if not is_inside_tree():
			return
		if next_wave <= 0.0:
			_spawn_group(stage)
			next_wave = maxf(stage.wave_interval, 2.0)
		await get_tree().create_timer(0.5).timeout
		elapsed += 0.5
		next_wave -= 0.5


func _on_died(_u: Unit) -> void:
	_remaining -= 1
	if _remaining <= 0:
		stage_cleared.emit()


## Эскорт: союзный объект идёт по точкам, враги нападают волнами.
## Победа — прибытие, поражение — смерть объекта.
func _run_escort(stage: EncounterStage) -> void:
	var escort := EscortUnit.new()
	escort.team = 0
	escort.path = stage.escort_path
	add_child(escort)
	if not stage.escort_path.is_empty():
		escort.global_position = stage.escort_path[0]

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
		Game.end_match(1)


func _make(s: SpawnDef) -> Unit:
	match s.kind:
		SpawnDef.Kind.BOSS:
			var b := Boss.new()
			b.team = s.team
			b.body_color = Color(0.78, 0.22, 0.28)
			return b
		SpawnDef.Kind.ORACLE:
			var o := Oracle.new()
			o.team = s.team
			o.body_color = Color(0.7, 0.35, 0.9)
			return o
		SpawnDef.Kind.DUMMY:
			var d := Dummy.new()
			d.team = s.team
			return d
		SpawnDef.Kind.ELITE:
			var e := Minion.new()
			e.team = s.team
			e.tier = 4.0
			e.body_color = Color(1.0, 0.55, 0.18)
			e.path = _march_path(s.team)
			return e
		_:
			var m := Minion.new()
			m.team = s.team
			m.body_color = Color(0.35, 0.58, 1.0) if s.team == 0 else Color(1.0, 0.4, 0.33)
			m.path = _march_path(s.team)
			return m


func _march_path(team: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	out.append(Vector3(-15.0, 0.0, 0.0) if team == 1 else Vector3(15.0, 0.0, 0.0))
	return out
