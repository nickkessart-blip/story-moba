extends Node
## Музыка: спокойная для меню и боевая для миссий. Оба трека оригинальные.
## Автолоад: Music.

const CALM := "res://assets/audio/music/ash-drift.ogg"
const BATTLE := "res://assets/audio/music/battle.wav"

var _player: AudioStreamPlayer
var _current := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name().to_lower() == "headless":
		return
	_player = AudioStreamPlayer.new()
	_player.volume_db = -16.0
	add_child(_player)
	_player.finished.connect(_on_finished)


func play_calm() -> void:
	_play(CALM)


func play_battle() -> void:
	_play(BATTLE)


func _play(path: String) -> void:
	if _player == null or _current == path:
		return
	var stream = load(path)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_player.stream = stream
	_player.play()
	_current = path


func _on_finished() -> void:
	if _player != null and _player.stream != null:
		_player.play()


func _exit_tree() -> void:
	if _player:
		_player.stop()
		_player.stream = null
		_player.free()
		_player = null
