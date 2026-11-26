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
			var offset := Vector3(randf_range(-s.spread, s.spread), 0.0, randf_range(-s.spread, s.spread))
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


func _make(s: SpawnDef) -> Unit:
	match s.kind:
		SpawnDef.Kind.BOSS:
			var b := Boss.new()
			b.team = s.team
			b.body_color = Color(0.78, 0.22, 0.28)
			return b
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
