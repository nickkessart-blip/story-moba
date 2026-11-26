extends Node
## Тихое окружение под музыку: ветер в меню/арене и руинах, костёр в лагере.
## Два плеера для кроссфейда; в headless не создаются. Автолоад: Ambience.

const WIND := "res://assets/audio/ambience/wind.wav"
const FIRE := "res://assets/audio/ambience/fire.wav"
const TARGET_DB := -28.0
const CROSSFADE := 1.0
const SILENT_DB := -70.0

var _a: AudioStreamPlayer
var _b: AudioStreamPlayer
var _active: AudioStreamPlayer
var _current := ""
var _tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name().to_lower() == "headless":
		return
	_a = AudioStreamPlayer.new()
	_b = AudioStreamPlayer.new()
	for p in [_a, _b]:
		p.volume_db = SILENT_DB
		p.bus = "Ambience"
		add_child(p)


func play_menu() -> void:
	_play(WIND, -30.0)


func play_arena() -> void:
	_play(WIND, -32.0)


func play_hub(ruins := false) -> void:
	if ruins:
		_play(WIND, -30.0)
	else:
		_play(FIRE, -26.0)


func stop() -> void:
	if _active == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var old := _active
	_tween = create_tween()
	_tween.tween_property(old, "volume_db", SILENT_DB, CROSSFADE)
	_tween.tween_callback(func() -> void:
		old.stop()
		old.stream = null
	)
	_active = null
	_current = ""


func _play(path: String, db: float) -> void:
	if _a == null:
		return
	if path == _current and _active != null and _active.playing:
		return
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStreamWAV
	if stream == null:
		return
	# Петля по длине сэмпла: импорт может быть QOA/ADPCM, поэтому не считаем байты.
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = maxi(1, int(stream.get_length() * float(stream.mix_rate)))

	var incoming: AudioStreamPlayer = _b if _active == _a else _a
	var outgoing := _active
	if _tween != null and _tween.is_valid():
		_tween.kill()
	incoming.stop()
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()
	_active = incoming
	_current = path

	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(incoming, "volume_db", db, CROSSFADE)
	if outgoing != null and outgoing != incoming:
		_tween.tween_property(outgoing, "volume_db", SILENT_DB, CROSSFADE)
		_tween.chain().tween_callback(func() -> void:
			if outgoing != _active:
				outgoing.stop()
				outgoing.stream = null
		)


func _exit_tree() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	for p in [_a, _b]:
		if p != null:
			p.stop()
			p.stream = null
			p.free()
	_a = null
	_b = null
	_active = null
	_current = ""
