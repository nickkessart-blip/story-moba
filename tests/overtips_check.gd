extends Node3D
## QA овертипов: 40 юнитов, HudModel, отсечение за камерой и fallback OVERTIPS_OFF.
## Запуск: godot --headless --path . res://tests/overtips_check.tscn

var fails := 0
var _changed_ids: Array[int] = []


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	OS.set_environment("OVERTIPS_OFF", "")

	var world := WorldEnvironment.new()
	world.environment = EnvKit.environment("camp")
	add_child(world)

	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 42.0
	cam.position = Vector3(0.0, 9.0, 11.0)
	cam.look_at(Vector3(0.0, 0.6, 0.0), Vector3.UP)

	var model := HudModel.new()
	add_child(model)

	var layer := CanvasLayer.new()
	layer.layer = 8
	add_child(layer)
	var overtips := Overtips.new()
	overtips.model = model
	layer.add_child(overtips)
	overtips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var units: Array[Unit] = []
	var hero_a := _hero("atlas", 0, Vector3(-5.0, 0.0, -2.0))
	var hero_b := _hero("kenta", 0, Vector3(-3.0, 0.0, -2.0))
	var hero_c := _hero("mira", 0, Vector3(-1.0, 0.0, -2.0))
	var enemy_a := _hero("rin", 1, Vector3(1.0, 0.0, -2.0))
	var enemy_b := _hero("grom", 1, Vector3(3.0, 0.0, -2.0))
	var enemy_c := _hero("ten", 1, Vector3(5.0, 0.0, -2.0))
	units.append_array([hero_a, hero_b, hero_c, enemy_a, enemy_b, enemy_c])
	overtips.player = hero_a

	var boss := Boss.new()
	boss.team = 1
	add_child(boss)
	boss.global_position = Vector3(0.0, 0.0, 1.0)
	_still(boss)
	units.append(boss)

	# 32 обычных юнита; один выбран, 12 ранены, остальные полные.
	var selected: Unit = null
	for i in 32:
		var u := Unit.new()
		u.team = 1
		u.max_hp = 100.0
		u.hp = 100.0
		add_child(u)
		var col := i % 8
		var row := i / 8
		u.global_position = Vector3(-7.7 + float(col) * 2.2, 0.0, 2.2 + float(row) * 1.0)
		_still(u)
		units.append(u)
		if i == 0:
			selected = u
	overtips.player.target = selected
	for i in range(1, 13):
		units[7 + i].take_damage(20.0, hero_a)

	# Герой за камерой: модель его знает, но бар рисоваться не должен.
	var behind := _hero("ten", 0, Vector3(0.0, 0.0, 24.0))
	units.append(behind)

	if model.changed.is_connected(_on_changed) == false:
		model.changed.connect(_on_changed)
	model.scan_now()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame

	_check("40 units tracked", model.tracked_count() == 40, "count=%d" % model.tracked_count())
	_check("bars counted", overtips.last_bar_count > 0 and overtips.last_bar_count <= overtips.max_bars,
		"bars=%d candidates=%d" % [overtips.last_bar_count, overtips.last_candidate_count])
	print("QA_OVERTIPS_COUNTS units=%d bars=%d candidates=%d behind=%d" % [
		model.tracked_count(), overtips.last_bar_count, overtips.last_candidate_count,
		overtips.last_culled_behind])
	_check("heroes and boss shown", overtips.last_visible_ids.has(hero_a.net_id) \
		and overtips.last_visible_ids.has(boss.net_id), "hero/boss missing")
	_check("behind camera culled", not overtips.last_visible_ids.has(behind.net_id) \
		and overtips.last_culled_behind >= 1, "behind=%d culled=%d" % [
			int(overtips.last_visible_ids.has(behind.net_id)), overtips.last_culled_behind])
	_check("full hp minion hidden", not overtips.last_visible_ids.has(units[20].net_id),
		"full hp minion drew a bar")
	_check("selected full hp shown", overtips.last_visible_ids.has(selected.net_id),
		"selected minion missing")
	_check("3d bars hidden under overtips", not units[20]._bar.visible, "3d bar visible")

	hero_a.add_shield(25.0, 5.0)
	model.refresh_unit(hero_a)
	_check("shield in model", float(model.info(hero_a.net_id).get("shield", 0.0)) > 0.0,
		"shield missing")
	_check("bar limit", overtips.max_bars == 64, "max_bars=%d" % overtips.max_bars)
	var idle_changes := _changed_ids.size()
	await get_tree().create_timer(0.25).timeout
	_check("no duplicate changed signals", _changed_ids.size() == idle_changes,
		"changed grew from %d to %d" % [idle_changes, _changed_ids.size()])

	var damaged := units[7]
	var old_hp := float(model.info(damaged.net_id).get("hp", 0.0))
	damaged.take_damage(10.0, hero_a)
	await get_tree().process_frame
	var new_hp := float(model.info(damaged.net_id).get("hp", 0.0))
	_check("model updated by signal", new_hp < old_hp and _changed_ids.has(damaged.net_id),
		"old=%.1f new=%.1f signals=%d" % [old_hp, new_hp, _changed_ids.size()])

	damaged.take_damage(9999.0, hero_a)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("model cleared on death", not model.units.has(damaged.net_id),
		"dead unit stayed in model")

	# Fallback: OVERTIPS_OFF=1 возвращает старые 3D-бары.
	OS.set_environment("OVERTIPS_OFF", "1")
	layer.queue_free()
	model.queue_free()
	await get_tree().process_frame
	var fallback := Unit.new()
	fallback.team = 0
	fallback.max_hp = 50.0
	add_child(fallback)
	fallback.global_position = Vector3(0.0, 0.0, 0.0)
	await get_tree().process_frame
	_check("OVERTIPS_OFF disables layer", not Overtips.is_enabled() and not Overtips.is_active(),
		"enabled=%s active=%s" % [Overtips.is_enabled(), Overtips.is_active()])
	_check("fallback 3d bar visible", fallback._bar != null and fallback._bar.visible,
		"3d bar hidden in fallback")
	_check("fallback restores existing bars", units[20]._bar != null and units[20]._bar.visible,
		"existing 3d bar stayed hidden")

	OS.set_environment("OVERTIPS_OFF", "")
	print("QA_OVERTIPS %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _hero(id: String, team: int, pos: Vector3) -> Hero:
	var h := Hero.new()
	h.hero_def = Catalog.hero_by_id(id)
	h.team = team
	add_child(h)
	h.global_position = pos
	_still(h)
	return h


## Отключаем AI, чтобы 40 юнитов не перебили друг друга во время проверки.
func _still(u: Unit) -> void:
	u.set_process(false)
	u.set_physics_process(false)
	u.velocity = Vector3.ZERO


func _on_changed(unit_id: int) -> void:
	_changed_ids.append(unit_id)


func _check(name: String, ok: bool, detail := "") -> void:
	if ok:
		return
	fails += 1
	print("QA_OVERTIPS_FAIL ", name, " (", detail, ")")
