extends Node
## Фоновая музыка. Оригинальный трек AshVeil (ash-drift.ogg), не чужая музыка.
## Автолоад: Music.

const TRACK := "res://assets/audio/music/ash-drift.ogg"

var _player: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name().to_lower() == "headless":
		return
	var stream = load(TRACK)
	if stream == null:
		return
	if stream is AudioStreamOggVorbis:
		stream.loop = true
	_player = AudioStreamPlayer.new()
	_player.stream = stream
	_player.volume_db = -16.0
	add_child(_player)
	_player.play()


func _exit_tree() -> void:
	if _player:
		_player.stop()
		_player.stream = null
		_player.free()
		_player = null
