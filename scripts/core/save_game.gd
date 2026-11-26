extends Node
## Сохранение: версионированный JSON, атомарная запись через .tmp + .bak.
## Автолоад: SaveGame. Путь — user://save.json
## (%APPDATA%\Godot\app_userdata\Story MOBA\save.json)

const PATH := "user://save.json"
const TMP := "user://save.json.tmp"
const BAK := "user://save.json.bak"
const VERSION := 1


func has_save() -> bool:
	return FileAccess.file_exists(PATH) or FileAccess.file_exists(BAK)


func write(payload: Dictionary) -> void:
	if OS.get_environment("QA_READONLY") == "1":
		return
	payload["version"] = VERSION
	var f := FileAccess.open(TMP, FileAccess.WRITE)
	if f == null:
		push_error("SaveGame: cannot open %s" % TMP)
		return
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()

	var d := DirAccess.open("user://")
	if d == null:
		return
	if d.file_exists("save.json"):
		if d.file_exists("save.json.bak"):
			d.remove("save.json.bak")
		d.rename("save.json", "save.json.bak")
	d.rename("save.json.tmp", "save.json")


func read() -> Dictionary:
	var path := PATH
	if not FileAccess.file_exists(path):
		path = BAK
	if not FileAccess.file_exists(path):
		return {}

	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var text := f.get_as_text()
	f.close()

	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = parsed

	var version := int(data.get("version", 0))
	if version == VERSION:
		return data
	return _migrate(data, version)


func clear() -> void:
	if OS.get_environment("QA_READONLY") == "1":
		return
	var d := DirAccess.open("user://")
	if d == null:
		return
	for name in ["save.json", "save.json.tmp", "save.json.bak"]:
		if d.file_exists(name):
			d.remove(name)


## Место для будущих миграций: старое -> новое. Пока возвращает пусто,
## чтобы битый/устаревший сейв не ломал игру, а начинал новую.
func _migrate(_data: Dictionary, _version: int) -> Dictionary:
	return {}
