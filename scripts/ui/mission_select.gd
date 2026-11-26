class_name MissionSelectUI
extends CanvasLayer
## Полноэкранный выбор миссии: карточки с описанием, тегами и лучшим временем.
## Фон — ключевой арт меню, если он импортирован.

signal closed

const KEYART := "res://assets/ui/menu_keyart.jpg"
const GOLD := Color(0.85, 0.7, 0.3)

var _grid: GridContainer
var _counter: Label


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	if ResourceLoader.exists(KEYART):
		var art := TextureRect.new()
		art.texture = load(KEYART)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.modulate = Color(0.55, 0.62, 0.75)
		add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.03, 0.72)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.075, 0.97)
	style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 18
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)

	var title := Label.new()
	title.text = "ВЫБОР МИССИИ"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 13)
	_counter.add_theme_color_override("font_color", Color(0.6, 0.66, 0.72))
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	header.add_child(_counter)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	box.add_child(_grid)
	_rebuild()

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(0, 38)
	back.add_theme_font_size_override("font_size", 16)
	back.pressed.connect(_close)
	box.add_child(back)


func _rebuild() -> void:
	for child in _grid.get_children():
		child.queue_free()

	var done := 0
	for id in Catalog.mission_list():
		if Progress.completed(id):
			done += 1
		_grid.add_child(_make_card(str(id)))
	_counter.text = "пройдено %d / %d" % [done, Catalog.mission_list().size()]


func _make_card(id: String) -> Control:
	var selected := id == Game.selected_mission_id
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(238, 142)
	card.add_theme_stylebox_override("panel", _card_style(selected, false))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)

	var mark := Label.new()
	mark.text = "✓" if Progress.completed(id) else ("◆" if selected else "·")
	mark.add_theme_font_size_override("font_size", 15)
	mark.add_theme_color_override("font_color", Color(0.55, 0.9, 0.62) if Progress.completed(id) else GOLD)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(mark)

	var title_label := Label.new()
	title_label.text = Catalog.mission_title(id)
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.78) if selected else Color(0.9, 0.93, 0.96))
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title_label)

	var tags := Label.new()
	tags.text = Catalog.mission_tags(id)
	tags.add_theme_font_size_override("font_size", 11)
	tags.add_theme_color_override("font_color", Color(0.45, 0.78, 0.8))
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tags)

	var desc := Label.new()
	desc.text = Catalog.mission_description(id)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.max_lines_visible = 2
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color(0.72, 0.77, 0.82))
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(desc)

	var best := Progress.best_time(id)
	var footer := Label.new()
	footer.text = ("лучшее: %d с" % int(best)) if best > 0.0 else "не пройдена"
	footer.add_theme_font_size_override("font_size", 11)
	footer.add_theme_color_override("font_color", Color(0.55, 0.8, 0.55) if best > 0.0 else Color(0.45, 0.5, 0.55))
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(footer)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_select.bind(id))
	btn.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", _card_style(selected, true)))
	btn.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", _card_style(selected, false)))
	card.add_child(btn)
	return card


func _card_style(selected: bool, hover: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.16, 0.14, 0.09) if selected else (Color(0.12, 0.14, 0.16) if hover else Color(0.075, 0.09, 0.105))
	style.border_color = GOLD if selected else (Color(0.45, 0.5, 0.55) if hover else Color(0.18, 0.21, 0.24))
	style.set_border_width_all(1)
	style.border_width_left = 4 if selected else 1
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	if hover:
		style.shadow_color = Color(0, 0, 0, 0.45)
		style.shadow_size = 8
	return style


func _select(id: String) -> void:
	Game.selected_mission_id = id
	closed.emit()
	queue_free()


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
