class_name LootChest
extends Node3D
## Сундук KayKit за боссом. Запечатан до смерти хранителя, открывается по F.
## Даёт 8–15 углей и случайную награду: реликвию или зелье.

const MODEL := "res://assets_src/thirdparty/dungeon/chest_gold.gltf"
const REACH := 3.0
const GOLD := Color(1.0, 0.78, 0.32)

var unlocked := false
var opened := false

var _model: Node3D
var _lid: Node3D
var _ring: MeshInstance3D
var _light: OmniLight3D
var _near := false
var _last_hint := ""
var _t := 0.0
var _seen_boss := false


func _ready() -> void:
	Net.chest_opened.connect(_on_chest_opened)
	var ps := load(MODEL) as PackedScene
	if ps != null:
		_model = ps.instantiate() as Node3D
		if _model != null:
			add_child(_model)
			NodeAvatar.dress_meshes(_model, Color(1.0, 0.96, 0.86))
			_lid = _model.find_child("chest_gold_lid", true, false) as Node3D
			if _lid == null:
				_lid = _model.find_child("chest_lid", true, false) as Node3D

	_ring = Fx.ring_node(1.15, Color(1.0, 0.72, 0.28, 0.42))
	_ring.position.y = 0.035
	_ring.visible = false
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.68, 0.28)
	_light.light_energy = 0.0
	_light.omni_range = 5.2
	_light.shadow_enabled = false
	_light.position.y = 1.1
	add_child(_light)

	EventBus.unit_died.connect(_on_unit_died)
	add_to_group("loot_chest")


func _process(delta: float) -> void:
	_t += delta
	# Клиент не получает EventBus.unit_died для хостовых юнитов: смотрим на
	# реплицированного босса (keeper или ghost-патриарх) и снимаем печать после смерти.
	if not unlocked and Game.net_mode == "client":
		var boss_alive := false
		for n in get_tree().get_nodes_in_group("boss"):
			if n is Unit:
				_seen_boss = true
				if (n as Unit).alive:
					boss_alive = true
		if _seen_boss and not boss_alive:
			_unlock()
	if _ring != null and _ring.visible:
		var pulse := 1.0 + sin(_t * 2.2) * 0.06
		_ring.scale = Vector3(pulse, 1.0, pulse)
		_ring.rotation.y += delta * 0.3

	if opened:
		return
	var hero := _local_hero()
	var near := hero != null and hero.global_position.distance_to(global_position) <= REACH
	_near = near
	var hint := ""
	if near:
		hint = "F — открыть сундук" if unlocked else "Сундук запечатан: победите босса"
	if hint != _last_hint:
		_set_hint(hint)


func _unhandled_input(event: InputEvent) -> void:
	if opened or not _near:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_F:
		return
	if not unlocked:
		_hud_toast("Сундук не поддаётся. Сначала падает хранитель.")
		return
	_open()


func _open(broadcast := true) -> void:
	if opened or not unlocked:
		return
	opened = true
	_near = false
	_set_hint("")
	if broadcast:
		Net.broadcast_chest_open(name)
	Sfx.play("level")
	Fx.spark_burst(get_parent(), global_position + Vector3(0.0, 1.0, 0.0), GOLD, 26, 5.0)
	Fx.impact_ring(get_parent(), global_position, 2.2, GOLD, 0.45)

	if _lid != null:
		var tw := create_tween()
		tw.tween_property(_lid, "rotation:x", -1.75, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	elif _model != null:
		var tw2 := create_tween()
		tw2.tween_property(_model, "scale", Vector3(1.08, 1.08, 1.08), 0.16)

	_give_loot()
	if _light != null:
		_light.light_energy = 1.6

	var fade := create_tween()
	fade.tween_interval(2.2)
	fade.tween_property(self, "scale", Vector3(0.02, 0.02, 0.02), 0.45)
	fade.tween_callback(queue_free)


func _give_loot() -> void:
	var embers := Game.rng.randi_range(8, 15)
	Progress.add_embers(embers)
	var reward := "Угли +%d" % embers
	var hero := _local_hero()
	if hero != null:
		if Game.rng.randf() < 0.55:
			var pool := Catalog.relic_pool()
			var relic: RelicDef = pool[Game.rng.randi_range(0, pool.size() - 1)]
			hero.apply_relic(relic)
			reward += " · реликвия: %s" % relic.title
		else:
			var heal := hero.max_hp * 0.45
			hero.set_hp(minf(hero.hp + heal, hero.max_hp))
			reward += " · зелье: +%d HP" % int(heal)
	_hud_toast("Сундук открыт · " + reward, 5.0)
	# Материальный лут: 3 предмета разлетаются вокруг сундука и подбираются ногами.
	var extras := ["gold", "nugget", "potion", "scroll", "torch", "lantern", "pickaxe", "copper"]
	for i in 3:
		var ang := TAU * float(i) / 3.0 + Game.rng.randf_range(-0.3, 0.3)
		var off := Vector3(cos(ang) * 0.95, 0.0, sin(ang) * 0.95)
		var drop_kind := String(extras[Game.rng.randi_range(0, extras.size() - 1)])
		if i == 0:
			drop_kind = "gold"
		LootDrop.spawn(get_parent(), global_position + off, drop_kind, Game.rng.randi_range(2, 5))
	# Шанс на снаряжение с аффиксами рядом с сундуком.
	if Game.rng.randf() < 0.55:
		var gear := ItemPickup.new()
		gear.instance = Catalog.random_gear_instance(14.0)
		get_parent().add_child(gear)
		gear.global_position = global_position + Vector3(1.35, 0.2, 0.0)


func _unlock() -> void:
	if unlocked or opened:
		return
	unlocked = true
	if _ring != null:
		_ring.visible = true
	if _light != null:
		_light.light_energy = 0.9
	Sfx.play("cast")
	_hud_toast("Печать снята: сундук ждёт (F).")


## Второй игрок открыл сундук — открываем локальную копию без повторного broadcast.
func _on_chest_opened(chest_name: String) -> void:
	if chest_name != name or opened:
		return
	unlocked = true
	_open(false)


func _on_unit_died(unit: Node, _killer: Node) -> void:
	if unit is DungeonMinion and (unit as DungeonMinion).kind == "keeper":
		_unlock()
	elif unit is Unit and (unit as Unit).is_in_group("boss"):
		_unlock()


func _local_hero() -> Hero:
	for n in get_tree().get_nodes_in_group("units"):
		if n is Hero:
			var h := n as Hero
			if h.is_player and h.is_local and h.alive:
				return h
	return null


func _set_hint(text: String) -> void:
	_last_hint = text
	var hud := _hud()
	if hud != null:
		hud.set_interact_hint(text)


func _hud_toast(text: String, seconds := 3.5) -> void:
	var hud := _hud()
	if hud != null:
		hud.toast(text, seconds)


func _hud() -> Hud:
	return get_tree().get_first_node_in_group("hud") as Hud


func _exit_tree() -> void:
	if _last_hint != "":
		_set_hint("")
