class_name RescueQuest
extends Node
## Цель деревни: поговорить с тремя жителями. Когда все спасены —
## на площади появляется дополнительный сундук. HUD показывает счётчик.

const NEEDED := 3
const CACHE_POS := Vector3(2.2, 0.075, 2.2)

var rescued := 0
var total := 0
var done := false

var _seen: Dictionary = {}
var _cache: LootChest
var _timer := 0.0


func _ready() -> void:
	add_to_group("rescue_quest")
	call_deferred("_scan")


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.25
	_scan()


func _scan() -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	for n in get_tree().get_nodes_in_group("rescue_npc"):
		if _seen.has(n) or not is_instance_valid(n):
			continue
		_seen[n] = true
		total += 1
		if n.has_signal("talked"):
			n.talked.connect(_on_talked)
		if bool(n.get("_spoke")):
			_on_talked(n)
	_update_hud()


func _on_talked(npc: Node) -> void:
	if done or not is_instance_valid(npc) or not _seen.has(npc):
		return
	if not npc.has_meta("rescue_counted"):
		npc.set_meta("rescue_counted", true)
		rescued += 1
		EventBus.villager_rescued.emit(rescued)
		Sfx.play("click")
		_update_hud()
		if rescued >= mini(NEEDED, total):
			_complete()


func _complete() -> void:
	done = true
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("toast"):
		hud.toast("Все жители спасены! На площади появился тайник.", 6.0)
	_set_hud("Все жители спасены", true)
	if _cache != null and is_instance_valid(_cache):
		return
	_cache = LootChest.new()
	_cache.name = "RescueCache"
	add_child(_cache)
	_cache.global_position = CACHE_POS
	_cache.unlocked = true
	_cache._unlock()


func _update_hud() -> void:
	if done:
		return
	_set_hud("Жители %d/%d" % [rescued, maxi(total, NEEDED)], total > 0)


func _set_hud(text: String, visible_now: bool) -> void:
	var hud := get_tree().get_first_node_in_group("hud")
	if hud != null and hud.has_method("set_rescue"):
		hud.set_rescue(text, visible_now)
