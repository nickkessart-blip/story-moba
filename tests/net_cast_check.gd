extends Node3D
## QA: client cast prediction rollback/accept (action_id, mana, cooldown).

var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	var h := Hero.new()
	h.hero_def = Catalog.kenta()
	h.team = 0
	h.is_player = false
	h.spawn_point = Vector3.ZERO
	add_child(h)
	await get_tree().process_frame
	h.level = 6
	h.mana = h.max_mana
	h.abilities[0].cooldown_left = 0.0
	var before_mana := h.mana
	var before_cd := h.abilities[0].cooldown_left
	h._pending_casts[77] = {"index": 0, "mana": before_mana, "cd": before_cd}
	h.mana = before_mana - 20.0
	h.abilities[0].cooldown_left = 3.0
	h._on_cast_result(77, false, 0.0, 0, 0.0)
	_check(absf(h.mana - before_mana) < 0.01, "reject restores mana")
	_check(absf(h.abilities[0].cooldown_left - before_cd) < 0.01, "reject restores cooldown")
	_check(not h._pending_casts.has(77), "pending cleared")

	h._pending_casts[78] = {"index": 0, "mana": before_mana, "cd": 0.0}
	h._on_cast_result(78, true, 42.0, 0, 1.25)
	_check(absf(h.mana - 42.0) < 0.01, "accept applies host mana")
	_check(absf(h.abilities[0].cooldown_left - 1.25) < 0.01, "accept applies host cooldown")

	h.abilities[0].cooldown_left = 0.0
	h.mana = h.max_mana
	var ok := h.apply_net_action("cast", [0, Vector3(1, 0, 0), 0])
	_check(ok, "host apply_net_action(cast) returns result")
	print("NET_CAST_CHECK %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	print("NET_CAST %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		fails += 1
