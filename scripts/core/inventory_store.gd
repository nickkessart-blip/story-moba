class_name InventoryStore
extends Node
## Постоянный инвентарь игрока: сумка, 3 слота экипировки, 3 расходника,
## сундук и лавка. Данные лежат в Progress (единый profile.json).

signal changed
signal used(item_id: String)

const BAG_SIZE := 24
const STASH_SIZE := 60
const CONSUMABLE_SLOTS := 3
const SLOTS := ["weapon", "armor", "trinket"]

var _inv: Dictionary = {}


func _ready() -> void:
	_ensure()
	if OS.get_environment("RESET_INVENTORY") == "1":
		clear_all()


func _ensure() -> void:
	var raw = Progress.data.get("inventory", {})
	if typeof(raw) != TYPE_DICTIONARY or raw.is_empty():
		_inv = _new_inventory()
		Progress.data["inventory"] = _inv
		Progress.save_data()
		return
	_inv = raw
	if not _inv.has("bag"):
		_inv["bag"] = []
	if not _inv.has("stash"):
		_inv["stash"] = []
	if not _inv.has("equipped"):
		_inv["equipped"] = {}
	if not _inv.has("consumables") or (_inv["consumables"] as Array).size() != CONSUMABLE_SLOTS:
		var slots: Array = []
		for i in CONSUMABLE_SLOTS:
			slots.append(null)
		_inv["consumables"] = slots
	if not _inv.has("next_uid"):
		_inv["next_uid"] = 1
	_auto_assign_starters()


func _auto_assign_starters() -> void:
	var empty := true
	for inst in consumables():
		if inst != null and not (inst as Dictionary).is_empty():
			empty = false
			break
	if not empty:
		return
	var wanted := ["potion_hp", "potion_mana"]
	for slot in mini(wanted.size(), CONSUMABLE_SLOTS):
		for i in bag().size():
			var inst = bag()[i]
			if inst == null:
				continue
			if String((inst as Dictionary).get("id", "")) == String(wanted[slot]):
				consumables()[slot] = inst
				bag().remove_at(i)
				break
	Progress.save_data()


func _new_inventory() -> Dictionary:
	var inv := {
		"bag": [], "stash": [], "equipped": {},
		"consumables": [null, null, null], "next_uid": 1,
	}
	# Стартовый набор, чтобы инвентарь не был пустым экраном.
	inv["bag"].append(_make_inst(inv, "blade", 1))
	inv["consumables"][0] = _make_inst(inv, "potion_hp", 2)
	inv["consumables"][1] = _make_inst(inv, "potion_mana", 1)
	return inv


func _make_inst(inv: Dictionary, def_id: String, qty := 1, rarity := -1) -> Dictionary:
	var def := Catalog.item_by_id(def_id)
	var uid := int(inv.get("next_uid", 1))
	inv["next_uid"] = uid + 1
	return {
		"uid": uid, "id": def_id, "qty": maxi(qty, 1),
		"rarity": int(def.rarity) if def != null and rarity < 0 else maxi(rarity, 0),
		"affixes": [],
	}


func bag() -> Array:
	return _inv.get("bag", [])


func stash() -> Array:
	return _inv.get("stash", [])


func equipped() -> Dictionary:
	return _inv.get("equipped", {})


func consumables() -> Array:
	return _inv.get("consumables", [null, null, null])


func make_instance(def_id: String, qty := 1, rarity := -1) -> Dictionary:
	return _make_inst(_inv, def_id, qty, rarity)


func def_of(inst: Dictionary) -> ItemDef:
	if inst == null or inst.is_empty():
		return null
	return Catalog.item_by_id(String(inst.get("id", "")))


func icon_for(inst: Dictionary) -> Texture2D:
	var def := def_of(inst)
	if def != null and def.icon_path != "" and ResourceLoader.exists(def.icon_path):
		return load(def.icon_path) as Texture2D
	return null


func rarity_color(rarity: int) -> Color:
	match rarity:
		ItemDef.Rarity.MAGIC:
			return Color(0.45, 0.70, 1.0)
		ItemDef.Rarity.RARE:
			return Color(1.0, 0.80, 0.35)
		ItemDef.Rarity.EPIC:
			return Color(0.80, 0.50, 1.0)
		_:
			return Color(0.85, 0.85, 0.82)


func _free_index(arr: Array, limit: int) -> int:
	if arr.size() < limit:
		return arr.size()
	for i in arr.size():
		if arr[i] == null or (arr[i] is Dictionary and (arr[i] as Dictionary).is_empty()):
			return i
	return -1


func add_item(def_id: String, qty := 1, rarity := -1) -> bool:
	var def := Catalog.item_by_id(def_id)
	if def == null:
		return false
	if def.stackable:
		for entry in bag():
			if entry == null:
				continue
			if String(entry.get("id", "")) == def_id and int(entry.get("qty", 0)) < def.max_stack:
				var can := mini(def.max_stack - int(entry["qty"]), qty)
				entry["qty"] = int(entry["qty"]) + can
				qty -= can
				if qty <= 0:
					_commit()
					return true
	var added := 0
	for i in qty:
		var idx := _free_index(bag(), BAG_SIZE)
		if idx < 0:
			break
		var inst := _make_inst(_inv, def_id, 1, rarity)
		if idx < bag().size():
			bag()[idx] = inst
		else:
			bag().append(inst)
		added += 1
	if added <= 0:
		return false
	_commit()
	return added >= qty


func remove_bag_index(index: int) -> void:
	if index < 0 or index >= bag().size():
		return
	bag().remove_at(index)
	_commit()


func find_bag(uid: int) -> int:
	for i in bag().size():
		if bag()[i] != null and int((bag()[i] as Dictionary).get("uid", -1)) == uid:
			return i
	return -1


func find_stash(uid: int) -> int:
	for i in stash().size():
		if stash()[i] != null and int((stash()[i] as Dictionary).get("uid", -1)) == uid:
			return i
	return -1


func equip(uid: int, hero: Hero = null) -> bool:
	var idx := find_bag(uid)
	if idx < 0:
		return false
	var inst: Dictionary = bag()[idx]
	var def := def_of(inst)
	if def == null or def.kind != ItemDef.Kind.GEAR:
		return false
	var key: String = SLOTS[int(def.slot)]
	var old = equipped().get(key)
	bag().remove_at(idx)
	equipped()[key] = inst
	if old != null and not (old as Dictionary).is_empty():
		var free := _free_index(bag(), BAG_SIZE)
		if free >= 0:
			if free < bag().size():
				bag()[free] = old
			else:
				bag().append(old)
	if hero != null:
		apply_to(hero)
	_commit()
	return true


func unequip(slot_key: String, hero: Hero = null) -> bool:
	var inst = equipped().get(slot_key)
	if inst == null or (inst as Dictionary).is_empty():
		return false
	var free := _free_index(bag(), BAG_SIZE)
	if free < 0:
		return false
	equipped().erase(slot_key)
	if free < bag().size():
		bag()[free] = inst
	else:
		bag().append(inst)
	if hero != null:
		apply_to(hero)
	_commit()
	return true


func apply_to(hero: Hero) -> void:
	if hero == null or hero.hero_def == null:
		return
	hero.equipment.clear()
	hero.item_damage = 1.0
	hero.item_hp = 0.0
	hero.item_cooldown = 1.0
	hero.item_heal = 1.0
	for key in SLOTS:
		var inst = equipped().get(key)
		if inst == null or (inst as Dictionary).is_empty():
			continue
		var def := def_of(inst)
		if def != null:
			hero.apply_item(def)


func equip_consumable(uid: int, slot: int) -> bool:
	if slot < 0 or slot >= CONSUMABLE_SLOTS:
		return false
	var idx := find_bag(uid)
	if idx < 0:
		return false
	var def := def_of(bag()[idx])
	if def == null or def.kind != ItemDef.Kind.CONSUMABLE:
		return false
	var old = consumables()[slot]
	consumables()[slot] = bag()[idx]
	bag().remove_at(idx)
	if old != null and (old as Dictionary).size() > 0:
		var free := _free_index(bag(), BAG_SIZE)
		if free >= 0:
			if free < bag().size():
				bag()[free] = old
			else:
				bag().append(old)
	_commit()
	return true


func use_consumable(slot: int, hero: Hero) -> bool:
	if slot < 0 or slot >= CONSUMABLE_SLOTS or hero == null or not hero.alive:
		return false
	var inst = consumables()[slot]
	if inst == null or (inst as Dictionary).is_empty():
		return false
	var def := def_of(inst)
	if def == null:
		return false
	if def.heal_percent > 0.0:
		hero.set_hp(minf(hero.hp + hero.max_hp * def.heal_percent, hero.max_hp))
	if def.mana_restore > 0.0:
		hero.mana = minf(hero.mana + def.mana_restore, hero.max_mana)
	if def.area_damage > 0.0:
		for n in get_tree().get_nodes_in_group("units"):
			if n is Unit:
				var u := n as Unit
				if u.alive and u.team != hero.team and u.global_position.distance_to(hero.global_position) <= def.area_radius:
					u.take_damage(def.area_damage, hero)
	if def.heal_percent > 0.0:
		Sfx.play("heal")
	else:
		Sfx.play("cast")
	var left := int(inst.get("qty", 1)) - 1
	if left <= 0:
		consumables()[slot] = null
	else:
		inst["qty"] = left
	used.emit(def.id)
	_commit()
	return true


func deposit(uid: int) -> bool:
	var idx := find_bag(uid)
	if idx < 0:
		return false
	if stash().size() >= STASH_SIZE:
		return false
	stash().append(bag()[idx])
	bag().remove_at(idx)
	_commit()
	return true


func withdraw(uid: int) -> bool:
	var idx := find_stash(uid)
	if idx < 0:
		return false
	var free := _free_index(bag(), BAG_SIZE)
	if free < 0:
		return false
	if free < bag().size():
		bag()[free] = stash()[idx]
	else:
		bag().append(stash()[idx])
	stash().remove_at(idx)
	_commit()
	return true


func sell(uid: int) -> bool:
	var idx := find_bag(uid)
	if idx < 0:
		return false
	var inst: Dictionary = bag()[idx]
	var def := def_of(inst)
	if def == null:
		return false
	var total := maxi(def.price, 1) * int(inst.get("qty", 1))
	Progress.add_embers(total)
	bag().remove_at(idx)
	_commit()
	return true


func buy(def_id: String) -> bool:
	var def := Catalog.item_by_id(def_id)
	if def == null or def.kind == ItemDef.Kind.MATERIAL:
		return false
	if Progress.embers() < def.price:
		return false
	if not add_item(def_id, 1):
		return false
	Progress.spend_embers(def.price)
	return true


## Полный сброс инвентаря (новая игра / QA).
func clear_all() -> void:
	_inv = _new_inventory()
	Progress.data["inventory"] = _inv
	Progress.save_data()
	changed.emit()


func sort_bag() -> void:
	bag().sort_custom(func(a, b) -> bool:
		if a == null:
			return false
		if b == null:
			return true
		var da := def_of(a)
		var db := def_of(b)
		if da == null or db == null:
			return da != null
		if da.kind != db.kind:
			return int(da.kind) < int(db.kind)
		if da.rarity != db.rarity:
			return int(da.rarity) > int(db.rarity)
		return da.title < db.title
	)
	_commit()


func stats_for(hero: Hero) -> Dictionary:
	var dmg := 1.0
	var hp := 0.0
	var cd := 1.0
	var heal := 1.0
	for key in SLOTS:
		var inst = equipped().get(key)
		if inst == null or (inst as Dictionary).is_empty():
			continue
		var def := def_of(inst)
		if def == null:
			continue
		dmg *= def.damage
		hp += def.hp
		cd *= def.cooldown
		heal *= def.heal
	return {
		"damage": dmg, "hp": hp, "cooldown": cd, "heal": heal,
		"hero": hero,
	}


func _commit() -> void:
	Progress.data["inventory"] = _inv
	Progress.save_data()
	changed.emit()
