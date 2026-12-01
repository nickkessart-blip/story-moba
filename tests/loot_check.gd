extends Node3D
## QA материального лута: спавн, автоподбор, начисление углей/лечение.

var fails := 0


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame
	await _test_gold_pickup()
	await _test_potion_pickup()
	await _test_chest_drops()
	print("QA_LOOT %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _hero() -> Hero:
	var h := Hero.new()
	h.hero_def = Catalog.hero_by_id("kenta")
	h.team = 0
	h.is_player = true
	h.is_local = true
	add_child(h)
	h.global_position = Vector3.ZERO
	return h


func _test_gold_pickup() -> void:
	var h := _hero()
	await get_tree().process_frame
	var before := Progress.embers()
	var drop := LootDrop.spawn(self, Vector3(0.5, 0.0, 0.0), "gold", 7)
	_check("loot spawned", drop != null)
	await get_tree().create_timer(1.0).timeout
	_check("loot embers", Progress.embers() >= before + 7)
	_check("loot collected", drop == null or not is_instance_valid(drop) or drop._taken)
	h.queue_free()
	await get_tree().process_frame


func _test_potion_pickup() -> void:
	var h := _hero()
	await get_tree().process_frame
	h.hp = h.max_hp * 0.4
	var before := h.hp
	var drop := LootDrop.spawn(self, Vector3(0.4, 0.0, 0.0), "potion", 1)
	_check("potion spawned", drop != null)
	await get_tree().create_timer(1.0).timeout
	_check("potion healed", h.hp > before + 5.0)
	h.queue_free()
	await get_tree().process_frame


func _test_chest_drops() -> void:
	var h := _hero()
	await get_tree().process_frame
	var chest := LootChest.new()
	chest.unlocked = true
	add_child(chest)
	chest.global_position = Vector3(0.0, 0.0, 0.6)
	await get_tree().process_frame
	chest._open()
	await get_tree().process_frame
	var drops := get_tree().get_nodes_in_group("loot_drop")
	_check("chest drops", drops.size() >= 3)
	for d in drops:
		if d is Node3D and d.global_position.distance_to(chest.global_position) < 3.0:
			d.queue_free()
	chest.queue_free()
	h.queue_free()
	await get_tree().process_frame
