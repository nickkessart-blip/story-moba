extends Node3D
## QA itemization: редкости, аффиксы, эффективные статы, вендор и дроп.

var fails := 0
var _hero: Hero


func _ready() -> void:
	OS.set_environment("QA_READONLY", "1")
	Game.net_mode = "solo"
	Game.start_match(7)
	await get_tree().process_frame
	Inventory.clear_all()
	_hero = Hero.new()
	_hero.hero_def = Catalog.hero_by_id("kenta")
	_hero.team = 0
	_hero.is_player = true
	_hero.is_local = true
	add_child(_hero)
	_hero.global_position = Vector3.ZERO
	await get_tree().process_frame

	_test_affix_math()
	_test_instance_equip()
	_test_sell_price()
	_test_vendor()
	await _test_ui()
	await _test_pickup()

	print("QA_ITEMIZATION %s fails=%d" % ["PASS" if fails == 0 else "FAIL", fails])
	get_tree().quit()


func _check(name: String, ok: bool) -> void:
	if not ok:
		fails += 1
		print("QA_FAIL ", name)


func _test_affix_math() -> void:
	_check("common no affixes", Catalog.roll_affixes(ItemDef.Rarity.COMMON).is_empty())
	_check("magic one affix", Catalog.roll_affixes(ItemDef.Rarity.MAGIC).size() == 1)
	_check("rare two affixes", Catalog.roll_affixes(ItemDef.Rarity.RARE).size() == 2)
	_check("epic three affixes", Catalog.roll_affixes(ItemDef.Rarity.EPIC).size() == 3)
	_check("rarity names", Catalog.rarity_name(2) == "Редкий")

	var def := Catalog.item_by_id("blade")
	var stats := Catalog.item_stats(def, [
		{"id": "dmg", "stat": "damage", "value": 10},
		{"id": "hp", "stat": "hp", "value": 30},
	])
	_check("affix damage", is_equal_approx(float(stats["damage"]), def.damage + 0.10))
	_check("affix hp", is_equal_approx(float(stats["hp"]), def.hp + 30.0))
	_check("affix text", Catalog.affix_text({"id": "cd", "value": 5}) == "−5% КД")
	var clean := Net._sanitize_gear({
		"id": "blade", "rarity": 2,
		"affixes": [{"id": "dmg", "stat": "damage", "value": 9}],
	})
	_check("net gear sanitize", int(clean.get("rarity", -1)) == 2
		and (clean.get("affixes", []) as Array).size() == 1)
	_check("net rejects bad gear", Net._sanitize_gear({"id": "nope"}).is_empty())


func _test_instance_equip() -> void:
	var inst := Inventory.make_instance("hammer", 1, ItemDef.Rarity.RARE, [
		{"id": "dmg", "stat": "damage", "value": 8},
		{"id": "hp", "stat": "hp", "value": 25},
	])
	_check("add instance", Inventory.add_instance(inst))
	var uid := 0
	for entry in Inventory.bag():
		if entry != null and String((entry as Dictionary).get("id", "")) == "hammer":
			uid = int((entry as Dictionary).get("uid", 0))
			break
	_check("instance uid", uid > 0)
	var before_hp := _hero.max_hp
	_check("equip instance", Inventory.equip(uid, _hero))
	var worn = Inventory.equipped().get("weapon")
	_check("affixes kept", worn is Dictionary and (worn as Dictionary).get("affixes", []).size() == 2)
	var totals := Inventory.gear_totals()
	_check("gear damage", float(totals["damage"]) > 1.25)
	_check("gear hp", float(totals["hp"]) >= 25.0)
	_check("hero damage applied", _hero.item_damage > 1.25)
	_check("hero hp applied", _hero.max_hp > before_hp + 1.0)
	_check("display title has affix", Inventory.display_title(worn).contains("+"))


func _test_sell_price() -> void:
	var common := Inventory.make_instance("blade", 1, ItemDef.Rarity.COMMON)
	var epic := Inventory.make_instance("blade", 1, ItemDef.Rarity.EPIC, [
		{"id": "dmg", "stat": "damage", "value": 10},
	])
	_check("epic costs more", Inventory.price_of(epic) > Inventory.price_of(common))
	var before := Progress.embers()
	var price := Inventory.price_of(epic)
	Inventory.add_instance(epic)
	var uid := 0
	for entry in Inventory.bag():
		if entry != null and int((entry as Dictionary).get("rarity", 0)) == ItemDef.Rarity.EPIC:
			uid = int((entry as Dictionary).get("uid", 0))
	_check("sell epic", Inventory.sell(uid))
	_check("sell price paid", Progress.embers() >= before + price)


func _test_vendor() -> void:
	Progress.data.erase("vendor")
	var stock := Inventory.vendor_stock()
	_check("vendor stock", stock.size() == 7)
	var gear_index := -1
	for i in stock.size():
		var inst: Dictionary = stock[i]
		if Catalog.item_by_id(String(inst.get("id", ""))).kind == ItemDef.Kind.GEAR:
			gear_index = i
			break
	_check("vendor has gear", gear_index >= 0)
	Progress.add_embers(1000)
	var before_embers := Progress.embers()
	var before_bag := Inventory.bag().size()
	var bought: Dictionary = (stock[gear_index] as Dictionary).duplicate(true)
	var price := Inventory.price_of(bought)
	_check("buy vendor gear", Inventory.buy_vendor(gear_index))
	_check("vendor spent embers", Progress.embers() <= before_embers - price)
	_check("vendor bag grew", Inventory.bag().size() > before_bag)
	_check("vendor stock shrank", Inventory.vendor_stock().size() < 7)
	var found := false
	for entry in Inventory.bag():
		if entry != null and String((entry as Dictionary).get("id", "")) == String(bought.get("id", "")):
			if int((entry as Dictionary).get("rarity", 0)) == int(bought.get("rarity", 0)):
				found = true
				break
	_check("bought rare item", found)


func _test_ui() -> void:
	var ui := InventoryUI.new()
	ui.hero = _hero
	ui.allow_vendor = true
	ui.start_tab = InventoryUI.TAB_VENDOR
	add_child(ui)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("vendor ui stock", ui._grid.get_child_count() == Inventory.vendor_stock().size())
	var gear_inst: Dictionary = {}
	for inst in Inventory.vendor_stock():
		var def := Inventory.def_of(inst)
		if def != null and def.kind == ItemDef.Kind.GEAR:
			gear_inst = (inst as Dictionary).duplicate(true)
			break
	_check("vendor ui gear", not gear_inst.is_empty())
	if not gear_inst.is_empty():
		ui._select_item(Inventory.def_of(gear_inst), gear_inst, "vendor")
		_check("vendor ui price", ui._detail_stats.text.contains("Цена:"))
		_check("vendor ui affix", ui._detail_stats.text.contains("◆"))
	ui.queue_free()
	await get_tree().process_frame


func _test_pickup() -> void:
	var before := Inventory.bag().size()
	var gear := ItemPickup.new()
	gear.instance = Catalog.random_gear_instance(100.0)
	add_child(gear)
	await get_tree().process_frame
	gear._on_body_entered(_hero)
	await get_tree().process_frame
	_check("pickup added instance", Inventory.bag().size() > before)
	if is_instance_valid(gear):
		gear.queue_free()
	await get_tree().process_frame
