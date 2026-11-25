class_name EncounterRunner
extends Node3D
## Проигрывает энкаунтер: этапы, спавн, ожидание зачистки, финальная башня.

signal stage_cleared

var encounter: EncounterDef
var tower: Tower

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

		if stage.requires_tower_death:
			if tower != null:
				tower.invulnerable = false
			if tower != null and tower.alive:
				await tower.died
		else:
			await _run_spawns(stage)

	EventBus.encounter_finished.emit()
	print("ENCOUNTER finished")
	Game.end_match(0)


func _run_spawns(stage: EncounterStage) -> void:
	_remaining = 0
	for s in stage.spawns:
		for n in s.count:
			var u := _make(s)
			add_child(u)
			var offset := Vector3(randf_range(-s.spread, s.spread), 0.0, randf_range(-s.spread, s.spread))
			u.global_position = s.at + offset
			_remaining += 1
			u.died.connect(_on_died)

	if _remaining <= 0:
		return
	await stage_cleared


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
