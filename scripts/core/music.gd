extends Node
## Музыка: контекстный саундтрек с кроссфейдом. Оба плеера нужны для плавной смены.
## Все треки — авторский процедурный синтез (см. docs/AUDIO.md). Автолоад: Music.

const MENU := "res://assets/audio/music_v2/menu.wav"
const CAMP := "res://assets/audio/music_v2/camp.wav"
const RUINS := "res://assets/audio/music_v2/ruins.wav"
const BATTLE_FOREST := "res://assets/audio/music_v2/battle_forest.wav"
const BATTLE_STONE := "res://assets/audio/music_v2/battle_stone.wav"
const BATTLE_SWAMP := "res://assets/audio/music_v2/battle_swamp.wav"
const BATTLE_ICE := "res://assets/audio/music_v2/battle_ice.wav"
const BOSS := "res://assets/audio/music_v2/boss.wav"
const RITUAL := "res://assets/audio/music_v2/ritual.wav"
const VICTORY := "res://assets/audio/music/victory.wav"
const DEFEAT := "res://assets/audio/music/defeat.wav"

## Целевая громкость и индивидуальные поправки под плотность трека.
const TARGET_DB := -14.0
const TRIM_MENU := -1.0
const TRIM_CAMP := -0.5
const TRIM_RUINS := -1.5
const TRIM_FOREST := 0.5
const TRIM_STONE := 0.0
const TRIM_SWAMP := -1.0
const TRIM_ICE := 1.0
const TRIM_BOSS := 1.5
const TRIM_RITUAL := -1.0
const TRIM_VICTORY := 0.5
const TRIM_DEFEAT := 0.0

const CROSSFADE := 1.2
const SILENT_DB := -80.0
const STINGER_HOLD := 5.5
const MUSIC_OUT := 1.5

## Миссии разведены по регионам: лагерь/лес, руины/камень, болото, лёд.
const MISSION_TRACKS := {
	"prologue": BATTLE_FOREST,
	"tutorial": BATTLE_FOREST,
	"defense": BATTLE_FOREST,
	"escort": BATTLE_FOREST,
	"siege": BATTLE_STONE,
	"warden": BATTLE_STONE,
	"oracle": BATTLE_SWAMP,
	"ritual": RITUAL,
	"colossus": BATTLE_ICE,
	"catacombs": BATTLE_STONE,
	"sunken_cave": BATTLE_SWAMP,
	"ash_village": RITUAL,
	"citadel": BATTLE_ICE,
}

var _player_a: AudioStreamPlayer
var _player_b: AudioStreamPlayer
var _stinger: AudioStreamPlayer
var _active: AudioStreamPlayer
var _current := ""
var _stinger_path := ""
var _fade_tween: Tween
var _stinger_tween: Tween
var _fade_token := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if DisplayServer.get_name().to_lower() == "headless":
		return
	_player_a = AudioStreamPlayer.new()
	_player_b = AudioStreamPlayer.new()
	_stinger = AudioStreamPlayer.new()
	var players: Array[AudioStreamPlayer] = [_player_a, _player_b, _stinger]
	for player in players:
		player.volume_db = SILENT_DB
		player.bus = "Music"
		add_child(player)
	_stinger.finished.connect(_on_stinger_finished)
	EventBus.boss_engaged.connect(_on_boss_engaged)
	EventBus.match_ended.connect(_on_match_ended)


# --- Публичный API -----------------------------------------------------------

func play_menu() -> void:
	_crossfade_to(MENU, TRIM_MENU)


func play_hub(ruins := false) -> void:
	if ruins:
		_crossfade_to(RUINS, TRIM_RUINS)
	else:
		_crossfade_to(CAMP, TRIM_CAMP)


func play_mission(mission_id: String) -> void:
	var path: String = MISSION_TRACKS.get(mission_id, BATTLE_FOREST)
	var trim := _trim_for(path)
	_crossfade_to(path, trim)


func play_boss() -> void:
	_crossfade_to(BOSS, TRIM_BOSS)


func play_victory() -> void:
	_play_stinger(VICTORY, TRIM_VICTORY)


func play_defeat() -> void:
	_play_stinger(DEFEAT, TRIM_DEFEAT)


## Старые точки входа: не ломаем вызовы из меню, лагеря и арены.
func play_calm() -> void:
	play_menu()


func play_battle() -> void:
	play_mission(Game.selected_mission_id)


# --- Плавные переходы --------------------------------------------------------

func _crossfade_to(path: String, trim_db: float) -> void:
	if _player_a == null:
		return
	if path == _current and _active != null and _active.playing:
		return
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_configure_loop(stream, true)

	var incoming: AudioStreamPlayer = _player_b if _active == _player_a else _player_a
	var outgoing := _active

	# Отменяем прежний переход и отложенное затухание после стингера.
	_fade_token += 1
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _stinger_tween != null and _stinger_tween.is_valid():
		_stinger_tween.kill()

	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	incoming.play()
	_active = incoming
	_current = path

	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade_tween.tween_property(incoming, "volume_db", TARGET_DB + trim_db, CROSSFADE)
	if outgoing != null and outgoing != incoming:
		_fade_tween.tween_property(outgoing, "volume_db", SILENT_DB, CROSSFADE)
		_fade_tween.chain().tween_callback(_stop_if_inactive.bind(outgoing))


func _stop_if_inactive(player: AudioStreamPlayer) -> void:
	if player == null or player == _active:
		return
	player.stop()
	player.stream = null
	player.volume_db = SILENT_DB


func _fade_out_music() -> void:
	if _active == null:
		return
	_fade_token += 1
	var token := _fade_token
	var player := _active
	# Трек уже уходит: повторный запрос того же трека должен запустить его заново.
	_current = ""
	var other := _player_b if player == _player_a else _player_a
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = create_tween().set_parallel(true)
	_fade_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_fade_tween.tween_property(player, "volume_db", SILENT_DB, MUSIC_OUT)
	if other != null and other.playing:
		_fade_tween.tween_property(other, "volume_db", SILENT_DB, MUSIC_OUT)
	_fade_tween.chain().tween_callback(_finish_silence.bind(player, token))


func _finish_silence(player: AudioStreamPlayer, token: int) -> void:
	if token != _fade_token or player != _active:
		return
	player.stop()
	player.stream = null
	player.volume_db = SILENT_DB
	_active = null
	_current = ""
	var other := _player_b if player == _player_a else _player_a
	if other != null:
		other.stop()
		other.stream = null
		other.volume_db = SILENT_DB


# --- Стингеры победы и поражения --------------------------------------------

func _play_stinger(path: String, trim_db: float) -> void:
	if _stinger == null:
		return
	if path == _stinger_path and _stinger.playing:
		return
	if not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	_configure_loop(stream, false)
	if _stinger_tween != null and _stinger_tween.is_valid():
		_stinger_tween.kill()
	_stinger.stream = stream
	_stinger.volume_db = TARGET_DB + trim_db
	_stinger.play()
	_stinger_path = path
	# Даём стингеру прозвучать и только потом убираем фоновую музыку.
	_stinger_tween = create_tween()
	_stinger_tween.tween_interval(STINGER_HOLD)
	_stinger_tween.tween_callback(_fade_out_music)


func _on_stinger_finished() -> void:
	_stinger_path = ""


# --- Служебное ---------------------------------------------------------------

func _configure_loop(stream: AudioStream, loops: bool) -> void:
	if stream is AudioStreamMP3:
		var mp3 := stream as AudioStreamMP3
		mp3.loop = loops
	elif stream is AudioStreamOggVorbis:
		var ogg := stream as AudioStreamOggVorbis
		ogg.loop = loops
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD if loops else AudioStreamWAV.LOOP_DISABLED
		if loops:
			wav.loop_begin = 0
			wav.loop_end = int(wav.get_length() * float(wav.mix_rate))


func _trim_for(path: String) -> float:
	var trim := TRIM_FOREST
	if path == MENU:
		trim = TRIM_MENU
	elif path == CAMP:
		trim = TRIM_CAMP
	elif path == RUINS:
		trim = TRIM_RUINS
	elif path == BATTLE_STONE:
		trim = TRIM_STONE
	elif path == BATTLE_SWAMP:
		trim = TRIM_SWAMP
	elif path == BATTLE_ICE:
		trim = TRIM_ICE
	elif path == BOSS:
		trim = TRIM_BOSS
	elif path == RITUAL:
		trim = TRIM_RITUAL
	return trim


func _on_boss_engaged(_boss_name: String) -> void:
	play_boss()


func _on_match_ended(winner_team: int) -> void:
	if winner_team == 0:
		play_victory()
	else:
		play_defeat()


func _exit_tree() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	if _stinger_tween != null and _stinger_tween.is_valid():
		_stinger_tween.kill()
	_fade_tween = null
	_stinger_tween = null
	_dispose_player(_player_a)
	_dispose_player(_player_b)
	_dispose_player(_stinger)
	_player_a = null
	_player_b = null
	_stinger = null
	_active = null
	_current = ""
	_stinger_path = ""


func _dispose_player(player: AudioStreamPlayer) -> void:
	if player == null:
		return
	player.stop()
	player.stream = null
	player.free()
