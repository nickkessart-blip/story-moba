extends Node
## Пользовательские настройки: громкость музыки/SFX/эмбиента и тряска камеры.
## Автолоад: Settings. Файл user://settings.json, шины Music/SFX/Ambience.

signal changed

const PATH := "user://settings.json"
const VERSION := 3
const BUSES := ["Music", "SFX", "Ambience"]

var music := 0.8
var sfx := 0.85
var ambience := 0.7
var shake := 1.0
var fps_cap := 0
var particles := 1.0
var minimap := true
var fog := true
var shadows := true
## 1.0 по умолчанию: на GT 620M авто-понижение до 0.65 давало «пиксели»,
## а выигрыш 1.0 → 0.8 в стрессе — всего несколько кадров.
var render_scale := 1.0
var auto_scale := false

var _fps_avg := 60.0
var _scale_timer := 0.0
var _scale_ceiling := 1.0
const SCALE_FLOOR := 0.85


func _ready() -> void:
	_load()
	# QA-переопределения для замеров без записи настроек.
	var qa_scale := OS.get_environment("QA_SCALE")
	if qa_scale != "" and qa_scale.is_valid_float():
		render_scale = clampf(qa_scale.to_float(), 0.5, 1.0)
	if OS.get_environment("QA_NO_FOG") == "1":
		fog = false
	if OS.get_environment("SHADOWS_OFF") == "1":
		shadows = false
	if OS.get_environment("AUTO_SCALE_OFF") == "1" or OS.get_environment("CAPTURE") != "":
		auto_scale = false
	if OS.get_environment("QA_LOW_PARTICLES") == "1":
		particles = 0.5
	var qa_fps := OS.get_environment("QA_FPS")
	if qa_fps != "" and qa_fps.is_valid_int():
		fps_cap = clampi(qa_fps.to_int(), 0, 240)
	_scale_ceiling = render_scale
	_ensure_buses()
	_apply()


## Авто-качество: держим ~60 fps, мягко меняя 3D-масштаб в диапазоне 0.65–потолок.
func _process(delta: float) -> void:
	if not auto_scale:
		return
	if DisplayServer.get_name().to_lower() == "headless":
		return
	var fps := float(Engine.get_frames_per_second())
	if fps <= 1.0:
		return
	_fps_avg = lerpf(_fps_avg, fps, clampf(delta * 0.6, 0.0, 1.0))
	_scale_timer += delta
	if _scale_timer < 2.0:
		return
	_scale_timer = 0.0
	var cur := render_scale
	if _fps_avg < 56.0 and cur > SCALE_FLOOR + 0.001:
		render_scale = maxf(cur - 0.05, SCALE_FLOOR)
		_apply_scale()
	elif _fps_avg > 59.0 and cur < _scale_ceiling - 0.001:
		render_scale = minf(cur + 0.03, _scale_ceiling)
		_apply_scale()


func _apply_scale() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = render_scale


func set_auto_scale(enabled: bool) -> void:
	auto_scale = enabled
	if not enabled:
		render_scale = _scale_ceiling
		_apply_scale()
	_save()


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


func set_fps_cap(value: int) -> void:
	fps_cap = clampi(value, 0, 240)
	_apply()
	_save()


func set_particles(value: float) -> void:
	particles = 1.0 if value >= 0.75 else 0.5
	_save()


func set_minimap(enabled: bool) -> void:
	minimap = enabled
	changed.emit()
	_save()


func set_fog(enabled: bool) -> void:
	fog = enabled
	changed.emit()
	_save()


func set_shadows(enabled: bool) -> void:
	shadows = enabled
	changed.emit()
	_save()


func set_render_scale(value: float) -> void:
	render_scale = clampf(value, 0.5, 1.0)
	_scale_ceiling = render_scale
	_apply()
	_save()


func apply_preset(low: bool) -> void:
	if low:
		render_scale = 0.6
		fog = false
		shadows = false
		particles = 0.5
		fps_cap = 60
	else:
		render_scale = 1.0
		fog = true
		shadows = true
		particles = 1.0
		fps_cap = 0
	_scale_ceiling = render_scale
	_apply()
	_save()


func _apply() -> void:
	_ensure_buses()
	_set_bus("Music", music)
	_set_bus("SFX", sfx)
	_set_bus("Ambience", ambience)
	Engine.max_fps = fps_cap
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = render_scale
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
	fps_cap = clampi(int(data.get("fps_cap", fps_cap)), 0, 240)
	particles = 1.0 if float(data.get("particles", particles)) >= 0.75 else 0.5
	minimap = bool(data.get("minimap", true))
	fog = bool(data.get("fog", true))
	shadows = bool(data.get("shadows", true))
	render_scale = clampf(float(data.get("render_scale", render_scale)), 0.5, 1.0)
	auto_scale = bool(data.get("auto_scale", true))
	_scale_ceiling = render_scale
	if int(data.get("version", 1)) < 3:
		# v3: авто-качество больше не роняет картинку до 0.65 по умолчанию.
		render_scale = 1.0
		auto_scale = false
	_scale_ceiling = render_scale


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
		"fps_cap": fps_cap,
		"particles": particles,
		"minimap": minimap,
		"fog": fog,
		"shadows": shadows,
		"render_scale": render_scale,
		"auto_scale": auto_scale,
	}, "\t"))
	f.close()
