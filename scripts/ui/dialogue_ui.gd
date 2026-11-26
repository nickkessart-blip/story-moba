class_name DialogueUI
extends CanvasLayer
## Оверлей диалога с портретом спикера. Ставит дерево на паузу.
## Текст печатается посимвольно; первый клик/пробел раскрывает строку, второй — листает.

signal finished

const TYPE_SPEED := 48.0

var _lines: Array[DialogueLine] = []
var _index := 0

var _panel: PanelContainer
var _portrait: TextureRect
var _portrait_frame: PanelContainer
var _speaker: Label
var _text: Label
var _hint: Label
var _arrow: Label

var _full_text := ""
var _revealed := 0.0
var _typing := false
var _time := 0.0


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.32)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var shade := TextureRect.new()
	shade.texture = _vertical_gradient()
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	for preset in [Control.PRESET_TOP_WIDE, Control.PRESET_BOTTOM_WIDE]:
		var bar := ColorRect.new()
		bar.color = Color(0.015, 0.02, 0.03, 0.96)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bar)
		bar.set_anchors_and_offsets_preset(preset)
		if preset == Control.PRESET_TOP_WIDE:
			bar.offset_bottom = 46.0
		else:
			bar.offset_top = -46.0

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 0.95)
	style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	style.set_border_width_all(1)
	style.border_width_left = 4
	style.set_corner_radius_all(8)
	style.set_content_margin_all(18)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.55)
	style.shadow_size = 14
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_left = 60
	_panel.offset_right = -60
	_panel.offset_top = -224
	_panel.offset_bottom = -34

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	_panel.add_child(row)

	_portrait_frame = PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(0.09, 0.11, 0.14, 1.0)
	frame.border_color = Color(0.85, 0.7, 0.3, 0.45)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(6)
	frame.set_content_margin_all(5)
	_portrait_frame.add_theme_stylebox_override("panel", frame)
	row.add_child(_portrait_frame)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(116, 116)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait_frame.add_child(_portrait)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	row.add_child(box)

	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 22)
	_speaker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	_speaker.add_theme_constant_override("shadow_offset_x", 1)
	_speaker.add_theme_constant_override("shadow_offset_y", 1)
	box.add_child(_speaker)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.35)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 18)
	_text.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_text)

	_hint = Label.new()
	_hint.text = "Пробел / ЛКМ — далее"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 12)
	_hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
	box.add_child(_hint)

	_arrow = Label.new()
	_arrow.text = "▸"
	_arrow.add_theme_font_size_override("font_size", 22)
	_arrow.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	_arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_arrow.visible = false
	box.add_child(_arrow)

	_panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_panel, "modulate:a", 1.0, 0.22)


func _vertical_gradient() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(0.01, 0.015, 0.02, 0.0))
	grad.set_color(1, Color(0.01, 0.015, 0.02, 0.88))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 0.0)
	tex.fill_to = Vector2(0.5, 1.0)
	return tex


func play(lines: Array[DialogueLine]) -> void:
	_lines = lines
	_index = 0
	if _lines.is_empty():
		_close()
		return
	_render()


func _render() -> void:
	if _index >= _lines.size():
		_close()
		return
	var line := _lines[_index]
	_speaker.text = line.speaker
	_full_text = line.text
	_text.text = _full_text
	_text.visible_characters = 0
	_revealed = 0.0
	_typing = true
	_arrow.visible = false
	_hint.text = "%d / %d   ·   Пробел / ЛКМ" % [_index + 1, _lines.size()]

	var texture := Portraits.for_hero(Portraits.id_for_speaker(line.speaker))
	_portrait.texture = texture
	_portrait.visible = texture != null
	_portrait.modulate.a = 0.0
	_portrait_frame.modulate.a = 0.7
	var tw := create_tween()
	tw.tween_property(_portrait, "modulate:a", 1.0, 0.16)
	tw.parallel().tween_property(_portrait_frame, "modulate:a", 1.0, 0.16)


func _process(delta: float) -> void:
	_time += delta
	if _arrow.visible:
		_arrow.modulate.a = 0.55 + 0.45 * sin(_time * 6.0)
	if not _typing:
		return
	_revealed += delta * TYPE_SPEED
	var total := _full_text.length()
	if _revealed >= float(total):
		_finish_typing()
	else:
		_text.visible_characters = int(_revealed)


func _finish_typing() -> void:
	_typing = false
	_text.visible_characters = -1
	_arrow.visible = true


func _advance() -> void:
	if _typing:
		_finish_typing()
		return
	_index += 1
	_render()


func _close() -> void:
	finished.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE or event.keycode == KEY_ENTER or event.keycode == KEY_ESCAPE:
			_advance()
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		get_viewport().set_input_as_handled()
