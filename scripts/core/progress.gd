extends Node
## Мета-прогресс: выбранные скины и результаты миссий.
## Файл user://progress.json. Автолоад: Progress.

const PATH := "user://progress.json"
const VERSION := 3
const HERO_MAX_LEVEL := 15
const TALENT_BRANCHES := ["power", "guard", "focus"]

var data: Dictionary = {
	"version": VERSION, "skins": {}, "missions": {}, "embers": 0,
	"unlocked": {}, "inventory": {}, "heroes": {},
}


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


# --- Постоянная прогрессия героя ---------------------------------------------

func _default_hero_state() -> Dictionary:
	return {
		"level": 1, "xp": 0.0, "points": 0,
		"talents": {"power": 0, "guard": 0, "focus": 0},
		"talent_picks": {},
	}


## Состояние героя в профиле. Создаётся при первом обращении, старые поля чинятся.
func hero_state(hero_id: String) -> Dictionary:
	var heroes: Dictionary = data.get("heroes", {})
	var created := false
	if not heroes.has(hero_id):
		heroes[hero_id] = _default_hero_state()
		data["heroes"] = heroes
		created = true
	var st: Dictionary = heroes[hero_id]
	if not st is Dictionary:
		st = _default_hero_state()
		heroes[hero_id] = st
		created = true
	if not st.has("level"):
		st["level"] = 1
		created = true
	if not st.has("xp"):
		st["xp"] = 0.0
		created = true
	if not st.has("points"):
		st["points"] = 0
		created = true
	if not st.has("talents") or not st["talents"] is Dictionary:
		st["talents"] = {"power": 0, "guard": 0, "focus": 0}
		created = true
	if not st.has("talent_picks") or not st["talent_picks"] is Dictionary:
		st["talent_picks"] = {}
		created = true
	var talents: Dictionary = st["talents"]
	for branch in TALENT_BRANCHES:
		if not talents.has(branch):
			talents[branch] = 0
			created = true
	st["level"] = clampi(int(st["level"]), 1, HERO_MAX_LEVEL)
	st["xp"] = maxf(float(st["xp"]), 0.0)
	st["points"] = maxi(int(st["points"]), 0)
	if created:
		_save()
	return st


func hero_level(hero_id: String) -> int:
	return int(hero_state(hero_id).get("level", 1))


func save_hero_state(hero_id: String, level: int, xp: float, points: int, talents: Dictionary, picks: Dictionary = {}) -> void:
	var heroes: Dictionary = data.get("heroes", {})
	var st: Dictionary = heroes.get(hero_id, _default_hero_state())
	st["level"] = clampi(level, 1, HERO_MAX_LEVEL)
	st["xp"] = maxf(xp, 0.0)
	st["points"] = maxi(points, 0)
	var clean := {}
	for branch in TALENT_BRANCHES:
		clean[branch] = clampi(int(talents.get(branch, 0)), 0, 3)
	st["talents"] = clean
	st["talent_picks"] = picks.duplicate(true)
	heroes[hero_id] = st
	data["heroes"] = heroes
	_save()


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
	if not data.has("heroes") or not data["heroes"] is Dictionary:
		data["heroes"] = {}
	data["version"] = VERSION


## v1 -> v3: не стираем прогресс, только добавляем новые секции.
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
	if not data.has("heroes") or not data["heroes"] is Dictionary:
		data["heroes"] = {}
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
