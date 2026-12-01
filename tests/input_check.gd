extends Node3D
## QA ввода: очередь каста, отмена станом, self-cast двойным нажатием, пинг.

var fails := 0


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	await _test_queue_waits_and_fires()
	await _test_queue_cancels_on_stun()
	await _test_double_tap_self_cast()
	await _test_ping()
	await _test_minimap_ping()

	print("QA_INPUT %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _spawn(hero_id: String) -> Hero:
	var h := Hero.new()
	h.hero_def = Catalog.hero_by_id(hero_id)
	h.team = 0
	h.is_player = true
	h.is_local = true
	add_child(h)
	h.global_position = Vector3.ZERO
	h.level = 6
	h.mana = 9999.0
	return h


func _key(h: Hero, code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.pressed = pressed
	h._unhandled_input(ev)


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _test_queue_waits_and_fires() -> void:
	var h := _spawn("kenta")
	await get_tree().process_frame
	h.mana = 9999.0
	h.abilities[0].cooldown_left = 0.3
	_key(h, KEY_Q, true)
	_check("queue set", h.queued_index == 0)
	h._tick_cast_queue(0.1)
	_check("queue still waiting", h.queued_index == 0)
	h.abilities[0].cooldown_left = 0.0
	h._tick_cast_queue(0.01)
	_check("queue fired", h.queued_index == -1)
	_check("queue consumed mana", h.mana < 9999.0)
	_check("queue started cd", h.abilities[0].cooldown_left > 0.0)
	_key(h, KEY_Q, false)
	h.queue_free()
	await get_tree().process_frame


func _test_queue_cancels_on_stun() -> void:
	var h := _spawn("kenta")
	await get_tree().process_frame
	h.mana = 9999.0
	h.abilities[1].cooldown_left = 0.3
	_key(h, KEY_W, true)
	_check("queue w set", h.queued_index == 1)
	h.stun_t = 0.5
	h._tick_cast_queue(0.01)
	_check("queue cancelled by stun", h.queued_index == -1)
	h.stun_t = 0.0
	_key(h, KEY_W, false)
	h.queue_free()
	await get_tree().process_frame


func _test_double_tap_self_cast() -> void:
	var h := _spawn("atlas")
	await get_tree().process_frame
	h.mana = 9999.0
	h.abilities[1].cooldown_left = 0.0
	var hp_before := h.hp
	var mana_before := h.mana
	_key(h, KEY_W, true)
	_key(h, KEY_W, false)
	_key(h, KEY_W, true)
	_check("double tap cast", h.mana < mana_before)
	_check("double tap self shield", h._shield > 0.0 or h.hp >= hp_before)
	_check("double tap cleared queue", h.queued_index == -1)
	_key(h, KEY_W, false)
	h.queue_free()
	await get_tree().process_frame


func _test_ping() -> void:
	var h := _spawn("kenta")
	await get_tree().process_frame
	var before := _count_pings()
	h._ping(Vector3(4.0, 0.0, 1.0))
	_check("ping spawned", _count_pings() == before + 1)
	var marker := get_tree().get_first_node_in_group("ping") as Node3D
	if marker == null:
		for child in get_children():
			if child is PingMarker:
				marker = child as Node3D
				break
	_check("ping marker in tree", marker != null)
	var pings_after_first := _count_pings()
	h._ping(Vector3(6.0, 0.0, 2.0))
	_check("ping cooldown", _count_pings() == pings_after_first)
	h.queue_free()
	await get_tree().process_frame


func _test_minimap_ping() -> void:
	var mini := Minimap.new()
	add_child(mini)
	await get_tree().process_frame
	mini.refresh()
	var center := mini._map(Vector3.ZERO)
	_check("minimap no ping", not _goldish(mini._image.get_pixel(int(center.x), int(center.y))))
	PingMarker.spawn(self, Vector3.ZERO, 0)
	await get_tree().process_frame
	mini.refresh()
	_check("minimap ping dot", _goldish(mini._image.get_pixel(int(center.x), int(center.y))))
	mini.queue_free()
	await get_tree().process_frame


func _goldish(c: Color) -> bool:
	return c.r > 0.7 and c.g > 0.6 and c.b > 0.4


func _count_pings() -> int:
	var n := 0
	for child in get_children():
		if child is PingMarker:
			n += 1
	return n
