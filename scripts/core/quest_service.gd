class_name QuestService
extends Node
## Журнал квестов и трекер целей. Состояние живёт в Progress.

signal changed

var _data: Dictionary = {}


func _ready() -> void:
	_ensure()
	EventBus.unit_died.connect(_on_unit_died)
	EventBus.artifact_charge.connect(_on_artifact_charge)
	EventBus.match_ended.connect(_on_match_ended)
	EventBus.villager_rescued.connect(_on_villager)


func _ensure() -> void:
	var raw = Progress.data.get("quests", {})
	if typeof(raw) != TYPE_DICTIONARY or raw.is_empty():
		raw = {"tracked": "", "states": {}}
		Progress.data["quests"] = raw
	_data = raw
	if not _data.has("states"):
		_data["states"] = {}
	if not _data.has("tracked"):
		_data["tracked"] = ""
	var states: Dictionary = _data["states"]
	for def in QuestDB.defs():
		if states.has(def.id):
			continue
		var status := "available"
		if def.category == QuestDef.Category.MAIN and Progress.completed(def.mission_id):
			status = "completed"
		states[def.id] = {"status": status, "counter": 0, "claimed": false}
	Progress.save_data()


## Полный сброс журнала (новая игра / QA).
func clear_all() -> void:
	_data = {"tracked": "", "states": {}}
	Progress.data["quests"] = _data
	_ensure()
	changed.emit()


func accept(id: String) -> bool:
	var def := QuestDB.by_id(id)
	if def == null:
		return false
	var st := _state(id)
	if String(st.get("status", "")) != "available":
		return false
	st["status"] = "active"
	st["counter"] = 0
	_track(id)
	_commit()
	return true


func track(id: String) -> bool:
	if QuestDB.by_id(id) == null:
		return false
	_track(id)
	_commit()
	return true


func claim(id: String) -> bool:
	var def := QuestDB.by_id(id)
	if def == null:
		return false
	var st := _state(id)
	if String(st.get("status", "")) != "completed" or bool(st.get("claimed", false)):
		return false
	if def.reward_embers > 0:
		Progress.add_embers(def.reward_embers)
	if def.reward_item != "":
		Inventory.add_item(def.reward_item, 1)
	st["claimed"] = true
	_commit()
	return true


func status(id: String) -> String:
	return String(_state(id).get("status", "available"))


func counter(id: String) -> int:
	return int(_state(id).get("counter", 0))


func claimed(id: String) -> bool:
	return bool(_state(id).get("claimed", false))


func progress_text(id: String) -> String:
	var def := QuestDB.by_id(id)
	if def == null:
		return ""
	var st := _state(id)
	var c := int(st.get("counter", 0))
	match def.objective:
		QuestDef.Objective.MISSION:
			return "Пройдите миссию «%s»" % Catalog.mission_title(def.mission_id)
		QuestDef.Objective.KILL:
			return "Убито: %d / %d" % [c, def.target]
		QuestDef.Objective.TALK:
			return "Жители: %d / %d" % [c, def.target]
		QuestDef.Objective.CHARGE:
			return "Заряд: %d / %d" % [c, def.target]
		_:
			return "Собрано: %d / %d" % [c, def.target]


func state_list(which: String) -> Array[QuestDef]:
	var out: Array[QuestDef] = []
	for def in QuestDB.defs():
		var s := status(def.id)
		if which == "active" and s == "active":
			out.append(def)
		elif which == "available" and s == "available":
			out.append(def)
		elif which == "completed" and s == "completed":
			out.append(def)
	return out


func tracked_id() -> String:
	return String(_data.get("tracked", ""))


## Сводка квестов, привязанных к миссии (для маркеров карты и лагеря).
func mission_quest_state(mission_id: String) -> Dictionary:
	var out := {"claimable": 0, "active": 0, "available": 0, "tracked": false}
	if mission_id == "":
		return out
	for def in QuestDB.defs():
		if def.mission_id != mission_id:
			continue
		var st := status(def.id)
		if st == "completed" and not claimed(def.id):
			out["claimable"] = int(out["claimable"]) + 1
		elif st == "active":
			out["active"] = int(out["active"]) + 1
		if def.category == QuestDef.Category.SIDE and st == "available":
			out["available"] = int(out["available"]) + 1
		if tracked_id() == def.id:
			out["tracked"] = true
	return out


func tracked_def() -> QuestDef:
	var id := tracked_id()
	if id == "":
		var active := state_list("active")
		if not active.is_empty():
			return active[0]
		return null
	return QuestDB.by_id(id)


func complete(id: String) -> void:
	var st := _state(id)
	if String(st.get("status", "")) == "completed":
		return
	st["status"] = "completed"
	_commit()


func auto_accept_for_mission(mission: String) -> void:
	for def in QuestDB.defs():
		if def.category == QuestDef.Category.SIDE and def.mission_id == mission:
			if status(def.id) == "available":
				accept(def.id)
	var main_id := "main_%s" % mission
	if status(main_id) == "available":
		accept(main_id)
	elif status(main_id) == "active":
		_track(main_id)
		_commit()


func _track(id: String) -> void:
	_data["tracked"] = id


func _state(id: String) -> Dictionary:
	var states: Dictionary = _data.get("states", {})
	if not states.has(id):
		states[id] = {"status": "available", "counter": 0, "claimed": false}
		_data["states"] = states
	return states[id]


func _commit() -> void:
	Progress.data["quests"] = _data
	Progress.save_data()
	changed.emit()


func _on_unit_died(unit: Node, _killer: Node) -> void:
	if not (unit is Unit) or (unit as Unit).team == 0:
		return
	for def in QuestDB.defs():
		if def.objective != QuestDef.Objective.KILL or status(def.id) != "active":
			continue
		var st := _state(def.id)
		st["counter"] = int(st.get("counter", 0)) + 1
		if int(st["counter"]) >= def.target:
			st["status"] = "completed"
	_commit()


func _on_artifact_charge(value: int, target: int, _label: String) -> void:
	for def in QuestDB.defs():
		if def.objective != QuestDef.Objective.CHARGE or status(def.id) != "active":
			continue
		if def.mission_id != "" and def.mission_id != Game.selected_mission_id:
			continue
		var st := _state(def.id)
		st["counter"] = mini(value, def.target)
		if value >= target and target >= def.target:
			st["status"] = "completed"
	_commit()


func _on_match_ended(winner: int) -> void:
	if winner != 0:
		return
	complete("main_%s" % Game.selected_mission_id)


func _on_villager(count: int) -> void:
	for def in QuestDB.defs():
		if def.objective != QuestDef.Objective.TALK or status(def.id) != "active":
			continue
		var st := _state(def.id)
		st["counter"] = mini(count, def.target)
		if int(st["counter"]) >= def.target:
			st["status"] = "completed"
	_commit()
