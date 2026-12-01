extends Node3D
## QA боевого фидбека: цифры урона, входящий урон, лечение.

var fails := 0


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	await _test_outgoing_number()
	await _test_heal_number()
	await _test_incoming_number()

	print("QA_JUICE %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _labels() -> Array:
	var out: Array = []
	for n in get_tree().current_scene.get_children():
		if n is Label3D and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _find_label(text: String) -> Label3D:
	for n in _labels():
		if (n as Label3D).text == text:
			return n as Label3D
	return null


func _test_outgoing_number() -> void:
	Juice.damage_number(Vector3(0.0, 1.0, 0.0), 42.0, false)
	await get_tree().process_frame
	_check("damage number", _find_label("42") != null)
	OS.delay_msec(60)


func _test_heal_number() -> void:
	Juice.heal_number(Vector3(1.0, 1.0, 0.0), 9.0)
	await get_tree().process_frame
	_check("heal number", _find_label("+9") != null)
	OS.delay_msec(60)


func _test_incoming_number() -> void:
	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id("kenta")
	hero.team = 0
	hero.is_player = true
	hero.is_local = true
	add_child(hero)
	hero.global_position = Vector3.ZERO
	var enemy := Minion.new()
	enemy.team = 1
	add_child(enemy)
	enemy.global_position = Vector3(3.0, 0.0, 0.0)
	await get_tree().process_frame
	hero.take_damage(30.0, enemy)
	await get_tree().process_frame
	var label := _find_label("30")
	_check("incoming number", label != null)
	_check("incoming red", label != null and label.modulate.r > label.modulate.g)
	hero.queue_free()
	enemy.queue_free()
	await get_tree().process_frame
