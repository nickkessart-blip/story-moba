extends Node
## Телеметрия миссии для плейтестов: события, смерти, уровни, этапы.
## Пишет user://telemetry.json. Без PII и без сети. Автолоад: Telemetry.

const PATH := "user://telemetry.json"
const MAX_EVENTS := 500

var _events: Array = []
var _meta: Dictionary = {}
var _start_ms := 0


func begin(mission: String, hero: String) -> void:
	_events.clear()
	_start_ms = Time.get_ticks_msec()
	_meta = {
		"version": 1,
		"mission": mission,
		"hero": hero,
		"started": Time.get_datetime_string_from_system(true),
	}


func event(kind: String, data := {}) -> void:
	if _meta.is_empty() or _events.size() >= MAX_EVENTS:
		return
	var entry := {"t": int(Game.match_time * 1000.0), "kind": kind}
	for key in data:
		entry[String(key)] = data[key]
	_events.append(entry)


func flush(result: String) -> void:
	if _meta.is_empty():
		return
	if OS.get_environment("QA_READONLY") == "1":
		return
	var payload := {"meta": _meta, "result": result, "duration": Game.match_time, "events": _events}
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(payload))
	f.close()


func finish(result: String) -> void:
	flush(result)
	_meta = {}
