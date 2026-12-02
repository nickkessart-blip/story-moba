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
	await _test_atlas_kit()
	await _test_kenta_kit()
	await _test_rin_kit()
	await _test_mira_kit()
	await _test_grom_kit()
	await _test_ten_kit()
	await _test_unique_kits()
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


func _dummy_at(pos: Vector3) -> Minion:
	var m := _dummy()
	m.global_position = pos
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


func _test_atlas_kit() -> void:
	var h := _spawn("atlas")
	var e := _dummy()
	e.global_position = Vector3(3.0, 0.0, 0.0)
	h.take_damage(50.0, e)
	_check("atlas resolve", h._rage > 0.0)
	_check("atlas passive dr", h.damage_taken_mult < h._base_damage_taken)
	var hp_before := e.hp
	await _cast(h, 0, e.global_position)
	_check("atlas burst damage", e.hp < hp_before)
	_check("atlas burst mark", e._mark_t > 0.0)
	var hp_after_q := e.hp

	await _cast(h, 1, h.global_position)
	var atlas_hp := h.hp
	h.take_damage(60.0, e)
	_check("atlas parry saved hp", h.hp >= atlas_hp - 1.0)
	_check("atlas parry counter", e.hp < hp_after_q)

	var before_pos := e.global_position
	await _cast(h, 2, e.global_position)
	_check("atlas push", e.global_position.distance_to(before_pos) > 0.5)

	await _cast(h, 3, h.global_position + Vector3(8.0, 0.0, 0.0))
	await get_tree().create_timer(2.2).timeout
	_check("atlas transform done", h._transform_phase == 0)
	_check("atlas turret", get_tree().get_nodes_in_group("atlas_turret").size() > 0)
	for n in get_tree().get_nodes_in_group("atlas_turret"):
		n.queue_free()
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_kenta_kit() -> void:
	var h := _spawn("kenta")
	var e := _dummy()
	e.global_position = Vector3(3.0, 0.0, 0.0)
	await _cast(h, 0, e.global_position)
	_check("kenta mark", e._mark_t > 0.0)
	e._face_yaw = 0.0
	await _cast(h, 1, e.global_position)
	_check("kenta blink behind", h.global_position.z < e.global_position.z - 0.4)
	var e2 := _dummy_at(Vector3(-3.0, 0.0, 0.0))
	var before := e.hp
	await _cast(h, 2, e.global_position)
	_check("kenta cone hit", e.hp < before)
	_check("kenta cone misses back", e2.hp >= 995.0)
	e.hp = 200.0
	await _cast(h, 3, e.global_position)
	_check("kenta execute marked", not e.alive or e.hp <= 0.0)
	h.queue_free()
	e.queue_free()
	e2.queue_free()
	await get_tree().process_frame


func _test_rin_kit() -> void:
	var h := _spawn("rin")
	var e := _dummy()
	e.global_position = Vector3(3.0, 0.0, 0.0)
	await _cast(h, 0, e.global_position)
	_check("rin line shot", e.hp < 1000.0)
	var after_q := e.hp
	var base_speed := e.move_speed
	await _cast(h, 1, e.global_position)
	await get_tree().create_timer(0.8).timeout
	_check("rin trap damage", e.hp < after_q)
	_check("rin trap slow", e.move_speed < base_speed)
	await _cast(h, 2, Vector3(1.0, 0.0, 0.0))
	_check("rin leap", h.global_position.distance_to(Vector3(1.0, 0.0, 0.0)) < 0.7)
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_mira_kit() -> void:
	var h := _spawn("mira")
	var ally := _spawn("mira")
	ally.global_position = Vector3(3.0, 0.0, 0.0)
	ally.hp = 100.0
	await _cast(h, 1, ally.global_position)
	await get_tree().create_timer(0.7).timeout
	_check("mira heal zone", ally.hp > 100.0)
	await _cast(h, 2, ally.global_position)
	_check("mira shield ally", ally._shield > 0.0)
	ally.stun_t = 1.5
	ally.hp = 200.0
	await _cast(h, 3, ally.global_position)
	_check("mira cleanse", ally.stun_t == 0.0 and ally.hp > 200.0)
	ally.hp = ally.max_hp
	var before_shield := ally._shield
	h._heal_unit(ally, 100.0, true)
	_check("mira overheal shield", ally._shield > before_shield)
	h.queue_free()
	ally.queue_free()
	await get_tree().process_frame


func _test_grom_kit() -> void:
	var h := _spawn("grom")
	var e1 := _dummy_at(Vector3(3.0, 0.0, 0.0))
	var e2 := _dummy_at(Vector3(4.0, 0.0, 0.0))
	e1.move_speed = 0.0
	e2.move_speed = 0.0
	var before1 := e1.hp
	var before2 := e2.hp
	await _cast(h, 3, e1.global_position)
	_check("grom chain first", e1.hp < before1)
	_check("grom chain second", e2.hp < before2)
	var before_q := e1.hp
	await _cast(h, 0, e1.global_position)
	await get_tree().create_timer(0.6).timeout
	_check("grom boomerang", e1.hp < before_q)
	h._grom_charges = 0
	h._perform_attack(e1)
	_check("grom charges", h._grom_charges > 0)
	h.queue_free()
	e1.queue_free()
	e2.queue_free()
	await get_tree().process_frame


func _test_ten_kit() -> void:
	var h := _spawn("ten")
	var e := _dummy()
	e.global_position = Vector3(3.0, 0.0, 0.0)
	await _cast(h, 2, h.global_position)
	var hp_before := h.hp
	var ehp_before := e.hp
	h.take_damage(100.0, e)
	_check("ten parry block", h.hp >= hp_before - 0.01)
	_check("ten parry counter", e.hp < ehp_before)
	await _cast(h, 1, Vector3(2.0, 0.0, 0.0))
	_check("ten decoy", h._decoys.size() > 0)
	e.global_position = Vector3(0.0, 0.0, 3.0)
	e._face_yaw = 0.0
	h.global_position = Vector3(0.0, 0.0, -2.0)
	_check("ten backstab", h._is_behind(e))
	for entry in h._decoys:
		var node = entry.get("unit")
		if node != null and is_instance_valid(node):
			node.queue_free()
	h.queue_free()
	e.queue_free()
	await get_tree().process_frame


func _test_unique_kits() -> void:
	var seen := {}
	for id in ["atlas", "kenta", "rin", "mira", "grom", "ten"]:
		var hd: HeroDef = Catalog.hero_by_id(id)
		var combo: Array = []
		for ability in hd.abilities:
			combo.append(int(ability.behavior))
		_check("%s four behaviors" % id, combo.size() == 4 and not combo.has(AbilityDef.Behavior.NONE))
		var key := str(combo)
		_check("%s unique qwer combo" % id, not seen.has(key))
		seen[key] = true


func _test_joints() -> void:
	for id in Catalog.hero_list():
		var h := _spawn(id)
		await get_tree().process_frame
		# Часть героев уже переведена на CC0-скелет (HeroAvatar): у неё нет
		# процедурных ArmL/LegL, но есть Skeleton3D и AnimationPlayer.
		var parts_rig := h._arm_l != null and h._elbow_l != null and h._leg_l != null and h._knee_l != null and h._foot_l != null
		var avatar_rig := h.visual_root != null and h.visual_root.find_child("HeroAvatar", true, false) != null \
			and h.visual_root.find_child("Skeleton3D", true, false) != null
		_check("%s rig" % id, parts_rig or avatar_rig)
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
			var avatar := h.visual_root.find_child("HeroAvatar", true, false) if h.visual_root != null else null
			_check("%s skin %d" % [id, skin], sil != null or avatar != null)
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
