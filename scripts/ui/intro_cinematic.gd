class_name IntroCinematic
extends Control
## Вводный пролог «Новой игры»: key art, титры и короткая предыстория.
## Esc/клик — пропустить. После пролога — обучение (main.tscn).

const KEYART := "res://assets/ui/menu_keyart.jpg"
const LINE_TIME := 4.4
const LINES := [
	{
		"title": "AETHERMOOR",
		"sub": "РАЗЛОМ",
		"text": "Мир держался на ядрах Нексусов. Пока одно из них не треснуло.",
	},
	{
		"title": "",
		"sub": "",
		"text": "Через трещину в Аэтермур хлынули чужие миры: герои, чудовища и осколки чужих небес.",
	},
	{
		"title": "",
		"sub": "",
		"text": "Тебя выбросило сюда вместе с эхом. Оно дерётся рядом — и не всегда подчиняется.",
	},
	{
		"title": "",
		"sub": "",
		"text": "Последний якорь — лагерь у разлома. Смотритель ждёт у костра.",
	},
	{
		"title": "ПОРА",
		"sub": "",
		"text": "Сначала — обучение. Потом — миссии.",
	},
]

var _art: TextureRect
var _title: Label
var _sub: Label
var _text: Label
var _hint: Label
var _fade: ColorRect
var _t := 0.0
var _done := false
var _skippable := false
var _line := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Music.play_menu()
	_build()
	_run()
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		_capture(capture)


func _capture(path: String) -> void:
	await get_tree().create_timer(2.2).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE %s" % path)
	get_tree().quit()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.006, 0.009, 0.014, 1.0)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_art = TextureRect.new()
	if ResourceLoader.exists(KEYART):
		_art.texture = load(KEYART)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.modulate = Color(0.48, 0.52, 0.62, 0.85)
	_art.pivot_offset = Vector2(640, 360)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_art)
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var wash := ColorRect.new()
	wash.color = Color(0.008, 0.012, 0.020, 0.62)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(700, 0)
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 56)
	_title.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 2)
	box.add_child(_title)

	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_size_override("font_size", 17)
	_sub.add_theme_color_override("font_color", UiStyle.CYAN)
	box.add_child(_sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	box.add_child(gap)

	_text = Label.new()
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 20)
	_text.add_theme_color_override("font_color", Color(0.90, 0.91, 0.88))
	_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_text.add_theme_constant_override("shadow_offset_x", 1)
	_text.add_theme_constant_override("shadow_offset_y", 1)
	box.add_child(_text)

	_hint = Label.new()
	_hint.text = "Esc / клик — пропустить"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.55, 0.58, 0.60, 0.8))
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hint)
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -240
	_hint.offset_top = -38
	_hint.offset_right = -24
	_hint.offset_bottom = -16

	_fade = ColorRect.new()
	_fade.color = Color(0.0, 0.0, 0.0, 1.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)
	_fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _run() -> void:
	print("INTRO_START")
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.0, 0.8)
	await tw.finished
	_skippable = true
	for i in LINES.size():
		if _done:
			return
		_line = i
		_show_line(i)
		await get_tree().create_timer(LINE_TIME).timeout
		if _done:
			return
		if i < LINES.size() - 1:
			var out := create_tween()
			out.tween_property(_text, "modulate:a", 0.0, 0.32)
			await out.finished
	_finish()


func _show_line(i: int) -> void:
	var line: Dictionary = LINES[i]
	_title.text = String(line.get("title", ""))
	_sub.text = String(line.get("sub", ""))
	_title.modulate.a = 1.0 if _title.text != "" else 0.0
	_sub.modulate.a = 1.0 if _sub.text != "" else 0.0
	_text.text = String(line.get("text", ""))
	_text.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_text, "modulate:a", 1.0, 0.45)


func _process(delta: float) -> void:
	_t += delta
	if _art != null:
		var s := 1.04 + sin(_t * 0.05) * 0.012
		_art.scale = Vector2(s, s)
		_art.offset_left = -18.0 + sin(_t * 0.04) * 8.0
		_art.offset_top = -14.0 + cos(_t * 0.035) * 5.0
		_art.offset_right = 18.0 + sin(_t * 0.04) * 8.0
		_art.offset_bottom = 14.0 + cos(_t * 0.035) * 5.0


func _finish() -> void:
	if _done:
		return
	_done = true
	print("INTRO_END")
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 1.0, 0.5)
	await tw.finished
	Game.new_game_intro = true
	get_tree().change_scene_to_file("res://main.tscn")


func _input(event: InputEvent) -> void:
	if not _skippable or _done:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		_finish()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed:
		_finish()
		get_viewport().set_input_as_handled()
