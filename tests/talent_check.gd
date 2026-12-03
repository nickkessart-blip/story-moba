extends Node3D
## QA талантов Атласа: выбор 1 из 3 по рядам, сохранение и реальные эффекты.

var fails := 0
var _hero: Hero


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame
	_reset_atlas()
	_hero = await _spawn_atlas()

	_check("tiers unlocked", _hero.talent_tier_unlocked() == 3)
	_check("three choices", _hero.talent_choices_for(1).size() == 3)
	_check("bad id rejected", not _hero.pick_talent(1, "nope"))
	_check("pick jump", _hero.pick_talent(1, "atlas_jump"))
	_check("one per tier", not _hero.pick_talent(1, "atlas_ricochet"))
	_check("has jump", _hero.has_talent("atlas_jump"))
	_check("persist pick", String(Progress.hero_state("atlas").get("talent_picks", {}).get(1, "")) == "atlas_jump")

	var again := await _spawn_atlas()
	_check("reload pick", again.has_talent("atlas_jump"))
	again.queue_free()
	await get_tree().process_frame

	await _test_jump(_hero)
	await _test_ricochet()
	_test_shield()
	await _test_artillery()
	await _test_ui(_hero)

	print("QA_TALENT %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _reset_atlas() -> void:
	var st := Progress.hero_state("atlas")
	st["level"] = 9
	st["xp"] = 0.0
	st["points"] = 0
	st["talents"] = {"power": 0, "guard": 0, "focus": 0}
	st["talent_picks"] = {}


func _spawn_atlas() -> Hero:
	var h := Hero.new()
	h.hero_def = Catalog.hero_by_id("atlas")
	h.team = 0
	h.is_player = true
	h.is_local = true
	add_child(h)
	h.global_position = Vector3.ZERO
	h.mana = 9999.0
	await get_tree().process_frame
	return h


func _dummy(pos: Vector3) -> Minion:
	var m := Minion.new()
	m.team = 1
	add_child(m)
	m.global_position = pos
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


func _test_jump(h: Hero) -> void:
	var e := _dummy(Vector3(4.0, 0.0, 0.0))
	await _cast(h, 2, e.global_position)
	_check("jump stun", e.stun_t > 0.0)
	e.queue_free()
	await get_tree().process_frame


func _test_ricochet() -> void:
	var h := await _spawn_atlas()
	var a := _dummy(Vector3(3.0, 0.0, 0.0))
	var b := _dummy(Vector3(5.0, 0.0, 0.0))
	h.talent_picks.clear()
	_check("pick ricochet", h.pick_talent(1, "atlas_ricochet"))
	await _cast(h, 0, a.global_position)
	_check("ricochet hit", b.hp < 1000.0)
	a.queue_free()
	b.queue_free()
	h.queue_free()
	await get_tree().process_frame


func _test_shield() -> void:
	var h := _hero
	h.talent_picks.clear()
	_check("pick shield", h.pick_talent(2, "atlas_shield"))
	h._rage = 100.0
	h._update_atlas_passive()
	_check("shield from resolve", h._shield > 0.0)


func _test_artillery() -> void:
	var h := await _spawn_atlas()
	h.talent_picks.clear()
	_check("pick artillery", h.pick_talent(3, "atlas_artillery"))
	await _cast(h, 3, Vector3(7.0, 0.0, 0.0))
	await get_tree().process_frame
	_check("artillery immediate", h._transform_phase == 0)
	_check("artillery turret", get_tree().get_nodes_in_group("atlas_turret").size() > 0)
	for n in get_tree().get_nodes_in_group("atlas_turret"):
		n.queue_free()
	h.queue_free()
	await get_tree().process_frame


func _test_ui(hero: Hero) -> void:
	var ui := TalentUI.new()
	ui.hero = hero
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("ui cards", ui._cards.size() == 3)
	_check("ui picks", ui._points != null and ui._points.text.contains("Выбрано"))
	ui.queue_free()
	await get_tree().process_frame
