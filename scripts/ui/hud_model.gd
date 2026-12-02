class_name HudModel
extends Node
## Лёгкая модель HUD: unit_id -> снимок параметров.
## Юниты не опрашиваются HUD/овертипами каждый кадр: модель сама собирает
## изменения по шине (урон/смерть/уровень) и низкочастотному скану группы.
## Сигнал changed(unit_id) приходит только когда снимок реально изменился.

signal changed(unit_id: int)
signal removed(unit_id: int)

## Низкая частота: 10 Гц хватает для баров, а сигналы урона приходят мгновенно.
@export var scan_interval := 0.1

## unit_id -> { hp, max_hp, shield, level, team, is_boss, is_hero,
##              respawn, alive, mana, max_mana, is_structure, display_name }
var units: Dictionary = {}

var _refs: Dictionary = {}
var _acc := 0.0
var _bus_ready := false


func _ready() -> void:
	_connect_bus()
	scan_now()


func _process(delta: float) -> void:
	if scan_interval <= 0.0:
		return
	_acc += delta
	if _acc < scan_interval:
		return
	_acc = 0.0
	scan_now()


func _connect_bus() -> void:
	if _bus_ready or EventBus == null:
		return
	_bus_ready = true
	EventBus.unit_damaged.connect(_on_unit_damaged)
	EventBus.unit_died.connect(_on_unit_died)
	EventBus.hero_leveled.connect(_on_hero_leveled)


## Скан группы units. Обновляет только реально изменившиеся снимки.
func scan_now() -> void:
	if not is_inside_tree():
		return
	var seen: Dictionary = {}
	for n in get_tree().get_nodes_in_group("units"):
		if not (n is Unit):
			continue
		var u := n as Unit
		if not is_instance_valid(u):
			continue
		var id := u.net_id
		seen[id] = true
		if not u.alive:
			if _refs.has(id):
				_remove(id)
			continue
		if not _refs.has(id) or _refs[id] != u:
			_refs[id] = u
		_refresh(u)

	for id in _refs.keys():
		if not seen.has(id):
			_remove(id)


## Разовый снимок конкретного юнита (для тестов и внешней интеграции).
func refresh_unit(unit: Unit, force := false) -> void:
	if unit == null or not is_instance_valid(unit):
		return
	var id := unit.net_id
	_refs[id] = unit
	_refresh(unit, force)


func info(unit_id: int) -> Dictionary:
	return units.get(unit_id, {})


func unit_ref(unit_id: int) -> Unit:
	var u = _refs.get(unit_id)
	if u == null:
		return null
	# Сначала is_instance_valid: `u is Unit` на освобождённом объекте даёт ошибку.
	if not is_instance_valid(u):
		_refs.erase(unit_id)
		return null
	if not u is Unit:
		return null
	return u as Unit


func tracked_count() -> int:
	return units.size()


## Публичный сброс записи: нужен при выходе кооп-игрока, пока сцена жива.
func forget(unit_id: int) -> void:
	_remove(unit_id)


func _refresh(u: Unit, force := false) -> void:
	var id := u.net_id
	var next := _snapshot(u)
	if not force and units.has(id) and _same(units[id], next):
		return
	units[id] = next
	changed.emit(id)


func _remove(id: int) -> void:
	if _refs.has(id):
		_refs.erase(id)
	if units.has(id):
		units.erase(id)
		removed.emit(id)


func _snapshot(u: Unit) -> Dictionary:
	var shield := 0.0
	var raw_shield = u.get("_shield")
	if raw_shield != null:
		shield = maxf(float(raw_shield), 0.0)
	var level := 1
	var raw_level = u.get("level")
	if raw_level != null:
		level = int(raw_level)
	var respawn := 0.0
	var raw_respawn = u.get("respawn")
	if raw_respawn != null:
		respawn = maxf(float(raw_respawn), 0.0)
	var display_name := ""
	var raw_name = u.get("display_name")
	if raw_name != null:
		display_name = str(raw_name)
	elif u is Hero and (u as Hero).hero_def != null:
		display_name = (u as Hero).hero_def.display_name
	return {
		"hp": maxf(u.hp, 0.0),
		"max_hp": maxf(u.max_hp, 1.0),
		"shield": shield,
		"level": level,
		"team": u.team,
		"is_boss": u is Boss or u is Colossus or u is Oracle or u.is_in_group("boss"),
		"is_hero": u is Hero,
		"respawn": respawn,
		"alive": u.alive,
		"mana": maxf(u.mana, 0.0),
		"max_mana": maxf(u.max_mana, 1.0),
		"is_structure": u is Tower,
		"display_name": display_name,
	}


func _same(a: Dictionary, b: Dictionary) -> bool:
	for key in b:
		if not a.has(key):
			return false
		var av = a[key]
		var bv = b[key]
		if typeof(av) == TYPE_FLOAT or typeof(bv) == TYPE_FLOAT:
			if not is_equal_approx(float(av), float(bv)):
				return false
		elif av != bv:
			return false
	return true


func _on_unit_damaged(unit: Node, _amount: float, _source: Node) -> void:
	if unit != null and is_instance_valid(unit) and unit is Unit:
		var u := unit as Unit
		_refs[u.net_id] = u
		_refresh(u)


func _on_hero_leveled(hero: Node, _level: int) -> void:
	if hero != null and is_instance_valid(hero) and hero is Unit:
		_refresh(hero as Unit)


func _on_unit_died(unit: Node, _killer: Node) -> void:
	if not (unit is Unit):
		return
	var u := unit as Unit
	var id := u.net_id
	if not units.has(id) and not _refs.has(id):
		return
	if units.has(id):
		units[id]["hp"] = 0.0
		units[id]["alive"] = false
		changed.emit(id)
	_remove(id)
