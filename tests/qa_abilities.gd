extends Node3D
## Временный QA-сценарий: прогоняет уникальные механики новых героев.

var fails := 0


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	await _test_tkach()
	await _test_bagram()
	await _test_zvezdny()
	await _test_assassin()
	await _test_lis()
	await _test_zhalo()
	await _test_milost()
	await _test_pepel()
	await _test_klinok()
	await _test_joints()
	await _test_skins()

	print("QA_ABILITIES %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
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


func _dummy() -> Minion:
	var m := Minion.new()
	m.team = 1
	add_child(m)
	m.global_position = Vector3(3.0, 0.0, 0.0)
	m.max_hp = 1000.0
	m.hp = 1000.0
	return m


func _cast(h: Hero, index: int, target: Vector3) -> void:
	h.mana = 9999.0
	h.abilities[index].cooldown_left = 0.0
	h.cast_ability(index, target)
	await get_tree().process_frame


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _test_tkach() -> void:
	var h := _spawn("tkach")
	var e := _dummy()
	await _cast(h, 0, e.global_position)
	_check("tkach mark", e._mark_t > 0.0)
	await _cast(h, 3, e.global_position)
	_check("tkach stun", e.stun_t > 0.0)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_bagram() -> void:
	var h := _spawn("bagram")
	var e := _dummy()
	await _cast(h, 3, e.global_position)
	_check("bagram stun", e.stun_t > 0.0)
	h._perform_attack(e)
	_check("bagram lifesteal", h.hp > 0.0)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_zvezdny() -> void:
	var h := _spawn("zvezdny")
	var e := _dummy()
	await _cast(h, 3, e.global_position)
	_check("zvezdny echo", h._echo_t > 0.0)
	var before := e.hp
	h._perform_attack(e)
	_check("zvezdny echo dmg", e.hp < before - h.attack_damage * 1.2)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_assassin() -> void:
	var h := _spawn("assassin")
	var e := _dummy()
	e.hp = 200.0
	await _cast(h, 3, e.global_position)
	_check("assassin execute", not e.alive)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_zhalo() -> void:
	var h := _spawn("zhalo")
	var e := _dummy()
	e.global_position = Vector3(5.0, 0.0, 0.0)
	var before := h.global_position.distance_to(e.global_position)
	await _cast(h, 0, e.global_position)
	_check("zhalo pull", h.global_position.distance_to(e.global_position) < before - 0.8)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_milost() -> void:
	var h := _spawn("milost")
	var ally := _spawn("mira")
	ally.global_position = Vector3(3.0, 0.0, 0.0)
	ally.hp = 200.0
	await _cast(h, 2, ally.global_position)
	_check("milost heal", ally.hp > 260.0)
	h.queue_free()
	ally.queue_free()
	await get_tree().process_frame


func _test_pepel() -> void:
	var h := _spawn("pepel")
	var e := _dummy()
	h.hp = 300.0
	h._perform_attack(e)
	_check("pepel lifesteal", h.hp > 300.0)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_klinok() -> void:
	var h := _spawn("klinok")
	var e := _dummy()
	h.mana = 9999.0
	h.abilities[1].cooldown_left = 0.0
	h.cast_ability(1, e.global_position)
	_check("klinok dash buff", h._dash_buff_t > 0.0)
	var before := e.hp
	h._perform_attack(e)
	_check("klinok buffed hit", e.hp < before - h.attack_damage * 1.2)
	await get_tree().process_frame
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_joints() -> void:
	for id in Catalog.hero_list():
		var h := _spawn(id)
		await get_tree().process_frame
		_check("%s rig" % id, h._arm_l != null and h._elbow_l != null and h._leg_l != null and h._knee_l != null and h._foot_l != null)
		if h._knee_l != null:
			var base: float = h._base_rot[h._knee_l].x
			h._gait = 1.0
			h._walk_phase = -PI * 0.5
			h._animate_limbs()
			_check("%s knee bend" % id, h._knee_l.rotation.x > base + 0.1)
		h.queue_free()
		await get_tree().process_frame


func _test_skins() -> void:
	for skin in Catalog.skin_count():
		Game.skin_index = skin
		for id in Catalog.hero_list():
			var h := _spawn(id)
			await get_tree().process_frame
			var sil := h.visual_root.find_child("Silhouette", true, false) if h.visual_root != null else null
			_check("%s skin %d" % [id, skin], sil != null)
			h.queue_free()
			await get_tree().process_frame
	var h := _spawn("atlas")
	await get_tree().process_frame
	Game.skin_index = 1
	h.refresh_skin()
	await get_tree().process_frame
	_check("skin rebuild 1", h.visual_root.find_child("Silhouette", true, false) != null)
	Game.skin_index = 2
	h.refresh_skin()
	await get_tree().process_frame
	_check("skin rebuild 2", h.visual_root.find_child("Silhouette", true, false) != null)
	h.queue_free()
	Game.skin_index = 0


func _test_lis() -> void:
	var h := _spawn("lis")
	var e := _dummy()
	await _cast(h, 2, e.global_position)
	_check("lis clone", h._clone_t > 0.0)
	await _cast(h, 0, e.global_position)
	await get_tree().process_frame
	_check("lis double cast", get_tree().get_nodes_in_group("projectiles").size() >= 2)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame
