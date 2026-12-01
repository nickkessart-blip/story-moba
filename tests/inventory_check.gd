extends Node3D
## QA инвентаря: добавление, экипировка, расходники, сундук, лавка, UI.

var fails := 0


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(1)
	await get_tree().process_frame

	var hero := Hero.new()
	hero.hero_def = Catalog.hero_by_id("kenta")
	hero.team = 0
	hero.is_player = true
	hero.is_local = true
	add_child(hero)
	hero.global_position = Vector3.ZERO
	await get_tree().process_frame

	await _test_add_equip(hero)
	await _test_consumable(hero)
	await _test_stash_vendor()
	await _test_ui(hero)

	print("QA_INVENTORY %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _test_add_equip(hero: Hero) -> void:
	Inventory.clear_all()
	await get_tree().process_frame
	_check("progress v3", int(Progress.data.get("version", 0)) == Progress.VERSION)
	var before := Inventory.bag().size()
	_check("add item", Inventory.add_item("hammer", 1))
	_check("bag grew", Inventory.bag().size() >= before + 1)
	var uid := 0
	for inst in Inventory.bag():
		if inst != null and String((inst as Dictionary).get("id", "")) == "hammer":
			uid = int((inst as Dictionary).get("uid", 0))
			break
	_check("hammer uid", uid > 0)
	_check("equip", Inventory.equip(uid, hero))
	_check("weapon equipped", not (Inventory.equipped().get("weapon", {}) as Dictionary).is_empty())
	_check("hero damage", hero.item_damage > 1.0)


func _test_consumable(hero: Hero) -> void:
	Inventory.add_item("potion_hp", 2)
	var uid := 0
	for inst in Inventory.bag():
		if inst != null and String((inst as Dictionary).get("id", "")) == "potion_hp":
			uid = int((inst as Dictionary).get("uid", 0))
			break
	_check("potion uid", uid > 0)
	_check("assign potion", Inventory.equip_consumable(uid, 0))
	hero.hp = hero.max_hp * 0.3
	var before := hero.hp
	_check("use potion", Inventory.use_consumable(0, hero))
	_check("potion healed", hero.hp > before + 10.0)


func _test_stash_vendor() -> void:
	var uid := 0
	for inst in Inventory.bag():
		if inst != null:
			uid = int((inst as Dictionary).get("uid", 0))
			break
	_check("stash uid", uid > 0)
	_check("deposit", Inventory.deposit(uid))
	var suid := int((Inventory.stash()[Inventory.stash().size() - 1] as Dictionary).get("uid", 0))
	_check("withdraw", Inventory.withdraw(suid))
	Progress.add_embers(500)
	var embers := Progress.embers()
	_check("buy", Inventory.buy("blade"))
	_check("spent embers", Progress.embers() < embers)
	var sell_uid := 0
	for inst in Inventory.bag():
		if inst != null and String((inst as Dictionary).get("id", "")) == "blade":
			sell_uid = int((inst as Dictionary).get("uid", 0))
			break
	_check("sell", Inventory.sell(sell_uid))


func _test_ui(hero: Hero) -> void:
	var ui := InventoryUI.new()
	ui.hero = hero
	ui.allow_stash = true
	ui.allow_vendor = true
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("inventory ui grid", ui._grid != null and ui._grid.get_child_count() >= 24)
	_check("inventory ui details", ui._detail_name != null)
	ui._switch_tab(InventoryUI.TAB_STASH)
	await get_tree().process_frame
	_check("inventory stash tab", ui._grid.get_child_count() >= 60)
	ui._switch_tab(InventoryUI.TAB_VENDOR)
	await get_tree().process_frame
	_check("inventory vendor tab", ui._grid.get_child_count() >= 7
		and ui._grid.get_child_count() == Inventory.vendor_stock().size())
	ui.queue_free()
	await get_tree().process_frame
