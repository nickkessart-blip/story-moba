extends Node
## Мета-прогресс: выбранные скины и результаты миссий.
## Файл user://progress.json. Автолоад: Progress.

const PATH := "user://progress.json"
const VERSION := 2

var data: Dictionary = {"version": VERSION, "skins": {}, "missions": {}, "embers": 0, "unlocked": {}, "inventory": {}}


func _ready() -> void:
	_load()


func skin_index(hero_id: String) -> int:
	return int(data.get("skins", {}).get(hero_id, 0))


func embers() -> int:
	return int(data.get("embers", 0))


func add_embers(amount: int) -> void:
	data["embers"] = embers() + amount
	_save()


func spend_embers(amount: int) -> bool:
	if amount < 0 or embers() < amount:
		return false
	data["embers"] = embers() - amount
	_save()
	return true


func skin_unlocked(hero_id: String, index: int) -> bool:
	if index <= 0:
		return true
	return int(data.get("unlocked", {}).get(hero_id, 0)) >= index


func unlock_skin(hero_id: String, index: int, cost: int) -> bool:
	if skin_unlocked(hero_id, index):
		return true
	if embers() < cost:
		return false
	data["embers"] = embers() - cost
	var unlocked: Dictionary = data.get("unlocked", {})
	unlocked[hero_id] = index
	data["unlocked"] = unlocked
	_save()
	return true


func set_skin(hero_id: String, index: int) -> void:
	data["skins"][hero_id] = index
	_save()


func completed(mission_id: String) -> bool:
	var m: Dictionary = data.get("missions", {}).get(mission_id, {})
	return str(m.get("result", "")) == "victory"


func completed_count() -> int:
	var count := 0
	for id in data.get("missions", {}):
		if completed(str(id)):
			count += 1
	return count


func best_time(mission_id: String) -> float:
	var m: Dictionary = data.get("missions", {}).get(mission_id, {})
	return float(m.get("best_time", 0.0))


func record(mission_id: String, result: String, duration: float, level: int, hero_id: String) -> void:
	var missions: Dictionary = data.get("missions", {})
	var m: Dictionary = missions.get(mission_id, {})
	m["attempts"] = int(m.get("attempts", 0)) + 1
	m["result"] = result
	m["level"] = level
	m["hero"] = hero_id
	if result == "victory":
		var best := float(m.get("best_time", 0.0))
		if best <= 0.0 or duration < best:
			m["best_time"] = duration
	missions[mission_id] = m
	data["missions"] = missions
	_save()


func _load() -> void:
	if not FileAccess.file_exists(PATH):
		return
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	data = parsed
	if int(data.get("version", 0)) < VERSION:
		_migrate()
	if not data.has("skins"):
		data["skins"] = {}
	if not data.has("missions"):
		data["missions"] = {}
	if not data.has("embers"):
		data["embers"] = 0
	if not data.has("unlocked"):
		data["unlocked"] = {}
	if not data.has("inventory"):
		data["inventory"] = {}
	data["version"] = VERSION


## v1 -> v2: не стираем прогресс, только добавляем новые секции.
func _migrate() -> void:
	if not data.has("skins"):
		data["skins"] = {}
	if not data.has("missions"):
		data["missions"] = {}
	if not data.has("embers"):
		data["embers"] = 0
	if not data.has("unlocked"):
		data["unlocked"] = {}
	if not data.has("inventory"):
		data["inventory"] = {}
	data["version"] = VERSION
	_save()


func save_data() -> void:
	_save()


func _save() -> void:
	if OS.get_environment("QA_READONLY") == "1":
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(data, "\t"))
	f.close()
