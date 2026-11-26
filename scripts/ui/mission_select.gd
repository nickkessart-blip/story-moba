class_name MissionSelectUI
extends CanvasLayer
## Полноэкранный выбор миссии: карточки с описанием и тегами.

signal closed

var _grid: GridContainer


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.98)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.1, 0.98)
	style.border_color = Color(0.85, 0.7, 0.3, 0.7)
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := Label.new()
	title.text = "ВЫБОР МИССИИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)

	_grid = GridContainer.new()
	_grid.columns = 3
	_grid.add_theme_constant_override("h_separation", 12)
	_grid.add_theme_constant_override("v_separation", 12)
	box.add_child(_grid)
	_rebuild()

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(0, 40)
	back.pressed.connect(_close)
	box.add_child(back)


func _rebuild() -> void:
	for child in _grid.get_children():
		child.queue_free()

	for id in Catalog.mission_list():
		var selected := id == Game.selected_mission_id
		var done := Progress.completed(id)
		var prefix := "✓ " if done else ("• " if selected else "")
		var card := Button.new()
		card.custom_minimum_size = Vector2(230, 132)
		card.add_theme_font_size_override("font_size", 14)
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.15, 0.145, 0.11) if selected else Color(0.1, 0.11, 0.12)
		style.border_color = Color(0.85, 0.7, 0.3) if selected else Color(0.2, 0.22, 0.25)
		style.set_border_width_all(2 if selected else 1)
		style.set_corner_radius_all(4)
		card.add_theme_stylebox_override("normal", style)
		var best := Progress.best_time(id)
		var time_line := ""
		if best > 0.0:
			time_line = "\nлучшее: %d с" % int(best)
		card.text = "%s%s\n%s\n%s%s" % [
			prefix,
			Catalog.mission_title(id),
			Catalog.mission_description(id),
			Catalog.mission_tags(id),
			time_line,
		]
		card.pressed.connect(_select.bind(id))
		_grid.add_child(card)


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
