extends Node3D
## QA: universal Space dash (P0 control decision).

var fails := 0


func _ready() -> void:
	await get_tree().process_frame
	var hero := Hero.new()
	hero.hero_def = Catalog.kenta()
	hero.team = 0
	hero.is_player = false
	hero.spawn_point = Vector3.ZERO
	add_child(hero)
	await get_tree().process_frame
	hero.global_position = Vector3(0, 0, 0)

	var start := hero.global_position
	var ok := hero._try_blink(Vector3(0, 0, 3.0))
	var moved := hero.global_position.distance_to(start)
	_check(ok, "blink accepted")
	_check(moved > 2.5 and moved <= Hero.BLINK_RANGE + 0.01, "blink distance %.2f" % moved)
	_check(hero.blink_cd > 0.0, "blink cooldown started")
	_check(not hero._try_blink(Vector3(0, 0, -3.0)), "second blink rejected on cooldown")
	hero.blink_cd = 0.0
	_check(hero._try_blink(Vector3(0, 0, -50.0)), "blink after cooldown")
	_check(hero.global_position.length() <= Hero.BLINK_RANGE + 0.01, "blink clamped to range")

	print("BLINK_CHECK %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit(0 if fails == 0 else 1)


func _check(ok: bool, label: String) -> void:
	print("BLINK %s %s" % ["ok" if ok else "FAIL", label])
	if not ok:
		fails += 1
