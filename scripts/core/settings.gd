extends Node
## Пользовательские настройки: громкость музыки/SFX/эмбиента и тряска камеры.
## Автолоад: Settings. Файл user://settings.json, шины Music/SFX/Ambience.

signal changed

const PATH := "user://settings.json"
const VERSION := 1
const BUSES := ["Music", "SFX", "Ambience"]

var music := 0.8
var sfx := 0.85
var ambience := 0.7
var shake := 1.0


func _ready() -> void:
	_load()
	_ensure_buses()
	_apply()


func set_music(value: float) -> void:
	music = clampf(value, 0.0, 1.0)
	_apply()
	_save()


func set_sfx(value: float) -> void:
	sfx = clampf(value, 0.0, 1.0)
	_apply()
	_save()


func set_ambience(value: float) -> void:
	ambience = clampf(value, 0.0, 1.0)
	_apply()
	_save()


func set_shake(value: bool) -> void:
	shake = 1.0 if value else 0.0
	changed.emit()
	_save()


func _apply() -> void:
	_ensure_buses()
	_set_bus("Music", music)
	_set_bus("SFX", sfx)
	_set_bus("Ambience", ambience)
	changed.emit()


func _ensure_buses() -> void:
	for bus_name in BUSES:
		if AudioServer.get_bus_index(bus_name) != -1:
			continue
		var idx := AudioServer.bus_count
		AudioServer.add_bus(idx)
		AudioServer.set_bus_name(idx, bus_name)
		AudioServer.set_bus_send(idx, "Master")


func _set_bus(bus_name: String, value: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var muted := value <= 0.001
	AudioServer.set_bus_mute(idx, muted)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(value, 0.001)))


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
	var data: Dictionary = parsed
	music = clampf(float(data.get("music", music)), 0.0, 1.0)
	sfx = clampf(float(data.get("sfx", sfx)), 0.0, 1.0)
	ambience = clampf(float(data.get("ambience", ambience)), 0.0, 1.0)
	shake = 1.0 if bool(data.get("shake", true)) else 0.0


func _save() -> void:
	if OS.get_environment("QA_READONLY") == "1":
		return
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"version": VERSION,
		"music": music,
		"sfx": sfx,
		"ambience": ambience,
		"shake": shake > 0.5,
	}, "\t"))
	f.close()
