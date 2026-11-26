extends Node
## Короткие SFX: клик, удар, каст, лечение, смерть, уровень.
## Звуки сгенерированы tools/gen_sfx.py, сторонних лицензий нет.
## Автолоад: Sfx. В headless плееры не создаются.
## Загрузка runtime, а не preload: на чистом checkout WAV ещё не импортирован
## в момент первого парсинга скрипта.

const PATHS := {
	"click": "res://assets/audio/sfx/click.wav",
	"hit": "res://assets/audio/sfx/hit.wav",
	"cast": "res://assets/audio/sfx/cast.wav",
	"heal": "res://assets/audio/sfx/heal.wav",
	"death": "res://assets/audio/sfx/death.wav",
	"level": "res://assets/audio/sfx/level.wav",
	"step": "res://assets/audio/sfx/step.wav",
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
	if _cache.has(sound):
		return _cache[sound]
	var path: String = PATHS.get(sound, "")
	if path == "" or not ResourceLoader.exists(path):
		return null
	var res = load(path)
	if res is AudioStream:
		_cache[sound] = res
		return res
	return null


func _exit_tree() -> void:
	for p in _players:
		p.stop()
		p.stream = null
	_players.clear()
	_cache.clear()
