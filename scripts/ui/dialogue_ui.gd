class_name DialogueUI
extends CanvasLayer
## Оверлей диалога с портретом спикера. Ставит дерево на паузу.

signal finished

var _lines: Array[DialogueLine] = []
var _index := 0

var _portrait: TextureRect
var _speaker: Label
var _text: Label
var _hint: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.35)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.94)
	style.border_color = Color(0.85, 0.7, 0.3, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 60
	panel.offset_right = -60
	panel.offset_top = -210
	panel.offset_bottom = -30

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	panel.add_child(row)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(110, 110)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_portrait)

	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	row.add_child(box)

	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 20)
	_speaker.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(_speaker)

	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.add_theme_font_size_override("font_size", 17)
	_text.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_text)

	_hint = Label.new()
	_hint.text = "Пробел / ЛКМ — далее"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 13)
	_hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
	box.add_child(_hint)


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
	_text.text = line.text
	_hint.text = "%d / %d   ·   Пробел / ЛКМ" % [_index + 1, _lines.size()]

	var texture := Portraits.for_hero(Portraits.id_for_speaker(line.speaker))
	_portrait.texture = texture
	_portrait.visible = texture != null


func _advance() -> void:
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
