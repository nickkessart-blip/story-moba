extends Node3D
## QA: stage guard + tower stage. Late death of a previous-stage unit must not
## close the current stage or push _remaining negative.

var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	var runner := EncounterRunner.new()
	add_child(runner)
	await get_tree().process_frame

	# --- late death from a previous stage
	runner._stage_id = 1
	runner._remaining = 0
	var stage := EncounterStage.new()
	stage.title = "T1"
	var spawn := SpawnDef.new()
	spawn.kind = SpawnDef.Kind.MINION
	spawn.count = 1
	spawn.team = 1
	spawn.at = Vector3(0, 0, 0)
	stage.spawns = [spawn]
	var spawned := runner._spawn_group(stage)
	_check(spawned == 1 and runner._remaining == 1, "spawn tags + count")
	var old_unit: Unit = null
	for n in runner.get_children():
		if n is Unit and int(n.get_meta("stage_id", -1)) == 1:
			old_unit = n
	_check(old_unit != null, "old unit tagged stage_id=1")

	# next stage starts, old enemy is still alive, then dies late
	runner._stage_id = 2
	runner._remaining = 1
	old_unit.take_damage(999999.0, null)
	await get_tree().process_frame
	_check(runner._remaining == 1, "late death ignored (remaining=%d)" % runner._remaining)

	# --- current-stage death still closes the stage
	var stage2 := EncounterStage.new()
	stage2.title = "T2"
	var spawn2 := SpawnDef.new()
	spawn2.kind = SpawnDef.Kind.MINION
	spawn2.count = 1
	spawn2.team = 1
	spawn2.at = Vector3(2, 0, 0)
	stage2.spawns = [spawn2]
	runner._remaining = 0
	runner._spawn_group(stage2)
	var cleared := [false]
	runner.stage_cleared.connect(func() -> void: cleared[0] = true)
	var new_unit: Unit = null
	for n in runner.get_children():
		if n is Unit and int(n.get_meta("stage_id", -1)) == 2 and n.alive:
			new_unit = n
	_check(new_unit != null, "new unit tagged stage_id=2")
	new_unit.take_damage(999999.0, null)
	await get_tree().process_frame
	_check(cleared[0] and runner._remaining == 0, "current death clears stage")

	# --- tower stage: invulnerable towers become vulnerable, count by alive
	var t1 := Tower.new()
	t1.team = 1
	t1.body_color = Color(1, 0.3, 0.2)
	add_child(t1)
	t1.global_position = Vector3(6, 0, 0)
	var t2 := Tower.new()
	t2.team = 1
	t2.body_color = Color(1, 0.3, 0.2)
	add_child(t2)
	t2.global_position = Vector3(9, 0, 0)
	t1.invulnerable = true
	t2.invulnerable = true
	runner.towers = [t1, t2]
	runner._stage_id = 3
	_check(runner._alive_towers() == 2, "two alive towers")
	runner._run_towers()
	await get_tree().process_frame
	_check(not t1.invulnerable and not t2.invulnerable, "towers vulnerable at stage")
	t1.take_damage(999999.0, null)
	t2.take_damage(999999.0, null)
	await get_tree().process_frame
	_check(runner._alive_towers() == 0, "tower victory by alive count")

	# --- tower missions actually have a TOWER stage
	var siege := Catalog.mission_by_id("siege")
	var has_tower := false
	for s in siege.stages:
		if s.kind == EncounterStage.Kind.TOWER:
			has_tower = true
	_check(has_tower, "siege has TOWER stage")

	print("ENCOUNTER_GUARD %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	print("GUARD %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		fails += 1
