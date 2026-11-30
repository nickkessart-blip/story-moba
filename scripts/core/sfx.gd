extends Node
## Короткие SFX: клик, удар, каст, лечение, смерть, уровень.
## Клик/удар/каст/смерть/шаг/лечение/уровень — Kenney CC0
## (ui-audio, impact-sounds, rpg-audio, music-jingles); рёв остался
## процедурным, аналога в паках нет. См. docs/RESOURCE_REPLACEMENT.md.
## Автолоад: Sfx. В headless плееры не создаются.
## Загрузка runtime, а не preload: на чистом checkout OGG/WAV ещё не импортирован
## в момент первого парсинга скрипта.

## Значение — один путь или массив вариантов: вариант выбирается случайно
## на каждый вызов, поэтому один и тот же удар не звучит механически.
const PATHS := {
	"click": [
		"res://assets/audio/sfx/click_1.ogg",
		"res://assets/audio/sfx/click_2.ogg",
		"res://assets/audio/sfx/click_3.ogg",
	],
	"hit": [
		"res://assets/audio/sfx/hit_1.ogg",
		"res://assets/audio/sfx/hit_2.ogg",
		"res://assets/audio/sfx/hit_3.ogg",
		"res://assets/audio/sfx/hit_4.ogg",
		"res://assets/audio/sfx/hit_5.ogg",
	],
	"cast": [
		"res://assets/audio/sfx/cast_1.ogg",
		"res://assets/audio/sfx/cast_2.ogg",
		"res://assets/audio/sfx/cast_3.ogg",
	],
	"heal": [
		"res://assets/audio/sfx/heal_1.ogg",
		"res://assets/audio/sfx/heal_2.ogg",
		"res://assets/audio/sfx/heal_3.ogg",
	],
	"death": [
		"res://assets/audio/sfx/death_1.ogg",
		"res://assets/audio/sfx/death_2.ogg",
	],
	"level": [
		"res://assets/audio/sfx/level_1.ogg",
		"res://assets/audio/sfx/level_2.ogg",
	],
	"step": [
		"res://assets/audio/sfx/step_1.ogg",
		"res://assets/audio/sfx/step_2.ogg",
		"res://assets/audio/sfx/step_3.ogg",
		"res://assets/audio/sfx/step_4.ogg",
		"res://assets/audio/sfx/step_5.ogg",
	],
	"roar": "res://assets/audio/sfx/roar.wav",
}

const POOL_SIZE := 8
const MIN_GAP_MS := 45

var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last: Dictionary = {}
var _cache: Dictionary = {}


func _ready() -> void:
	if DisplayServer.get_name().to_lower() == "headless":
		return
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		p.bus = "SFX"
		add_child(p)
		_players.append(p)


func play(sound: String) -> void:
	if _players.is_empty():
		return
	var now := Time.get_ticks_msec()
	if int(_last.get(sound, -1000)) + MIN_GAP_MS > now:
		return
	_last[sound] = now
	var stream := _stream_for(sound)
	if stream == null:
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = stream
	p.play()


func _stream_for(sound: String) -> AudioStream:
	var entry: Variant = PATHS.get(sound, "")
	var path := ""
	if entry is Array:
		var variants: Array = entry
		if variants.is_empty():
			return null
		path = String(variants[randi() % variants.size()])
	else:
		path = String(entry)
	if path == "" or not ResourceLoader.exists(path):
		return null
	if _cache.has(path):
		return _cache[path] as AudioStream
	var res = load(path)
	if res is AudioStream:
		_cache[path] = res
		return res
	return null


func _exit_tree() -> void:
	for p in _players:
		p.stop()
		p.stream = null
	_players.clear()
	_cache.clear()
