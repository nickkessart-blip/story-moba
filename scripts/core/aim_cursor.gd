class_name AimCursor
extends RefCounted
## Курсор прицеливания способности. В обычном режиме — системная стрелка,
## при удержании Q/W/E/R — прицел Kenney (CC0, kenney_crosshair-pack).
## Смена идемпотентна: CastPreview вызывает set_aiming() каждый кадр,
## Input.set_custom_mouse_cursor() дёргается только при переходе состояния.

const CURSOR_PATH := "res://assets/ui/cursors/crosshair_aim.png"
const HOTSPOT := Vector2(37.0, 37.0)

static var _aiming := false
static var _texture: Texture2D = null
static var _loaded := false


static func set_aiming(on: bool) -> void:
	if on == _aiming:
		return
	_aiming = on
	if DisplayServer.get_name().to_lower() == "headless":
		return
	if on:
		Input.set_custom_mouse_cursor(_load_texture(), Input.CURSOR_ARROW, HOTSPOT)
	else:
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


## Сброс при выходе из арены/смене сцены, чтобы прицел не «залип» в меню.
static func reset() -> void:
	_aiming = false
	if DisplayServer.get_name().to_lower() == "headless":
		return
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)


static func _load_texture() -> Texture2D:
	if _loaded:
		return _texture
	_loaded = true
	if ResourceLoader.exists(CURSOR_PATH):
		var res = load(CURSOR_PATH)
		if res is Texture2D:
			_texture = res
	return _texture
