class_name MissionSelectUI
extends CanvasLayer
## Полноэкранный выбор миссии: карточки с описанием, тегами и лучшим временем.
## Фон — ключевой арт меню, если он импортирован.

signal closed

## true — выбор миссии сразу запускает main.tscn (хаб/карта, QA MISSIONS=1).
var launch_on_select := false
## true — не сбрасывать continue_from_save (запуск из хаба после «Продолжить»).
var preserve_continue := false

const KEYART := "res://assets/ui/menu_keyart.jpg"

var _grid: GridContainer
var _counter: Label


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	if ResourceLoader.exists(KEYART):
		var art := TextureRect.new()
		art.texture = load(KEYART)
		art.material = UiStyle.paint_material()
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
	UiStyle.apply_container(panel, "stone")
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)

	var title := Label.new()
	title.text = "ВЫБОР МИССИИ"
	title.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_label(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 14)
	UiStyle.apply_label(_counter, "muted")
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	header.add_child(_counter)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 545)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.add_theme_constant_override("h_separation", 14)
	_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_grid)
	_rebuild()

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(0, 40)
	back.add_theme_font_size_override("font_size", 17)
	UiStyle.apply_button(back)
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
	card.custom_minimum_size = Vector2(238, 150)
	card.add_theme_stylebox_override("panel", _card_style(selected, false))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	box.add_child(head)

	var icon_path := "res://assets/ui/missions/%s.png" % id
	if ResourceLoader.exists(icon_path):
		var thumb := TextureRect.new()
		thumb.texture = load(icon_path)
		thumb.custom_minimum_size = Vector2(36, 36)
		thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		head.add_child(thumb)

	var mark := Label.new()
	mark.text = "✓" if Progress.completed(id) else ("◆" if selected else "·")
	mark.add_theme_font_size_override("font_size", 16)
	UiStyle.apply_label(mark, "body")
	mark.add_theme_color_override("font_color", UiStyle.COOL_GRAY if Progress.completed(id) else (UiStyle.GOLD_BRIGHT if selected else UiStyle.MUTED))
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(mark)

	var title_label := Label.new()
	title_label.text = Catalog.mission_title(id)
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiStyle.apply_label(title_label, "body")
	title_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT if selected else UiStyle.WARM_WHITE)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title_label)

	var tags := Label.new()
	tags.text = Catalog.mission_tags(id)
	tags.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(tags, "body")
	tags.add_theme_color_override("font_color", UiStyle.COOL_GRAY)
	tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(tags)

	var desc := Label.new()
	desc.text = Catalog.mission_description(id)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.max_lines_visible = 2
	desc.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(desc, "cool")
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(desc)

	var best := Progress.best_time(id)
	var footer := Label.new()
	footer.text = ("лучшее: %d с" % int(best)) if best > 0.0 else "не пройдена"
	footer.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(footer, "body")
	footer.add_theme_color_override("font_color", UiStyle.GOLD if best > 0.0 else UiStyle.MUTED)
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


func _card_style(selected: bool, hover: bool) -> StyleBox:
	if selected:
		return UiStyle.panel("card_selected_hover" if hover else "card_selected")
	if hover:
		return UiStyle.panel("card_hover")
	return UiStyle.panel("card")


func _select(id: String) -> void:
	Game.selected_mission_id = id
	if launch_on_select:
		if not preserve_continue:
			Game.continue_from_save = false
		Game.new_game_intro = false
		Game.after_tutorial = false
		closed.emit()
		get_tree().change_scene_to_file("res://main.tscn")
		return
	closed.emit()
	queue_free()


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
