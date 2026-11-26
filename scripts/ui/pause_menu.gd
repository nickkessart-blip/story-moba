class_name PauseMenu
extends CanvasLayer
## Пауза в одиночной миссии. Esc — открыть/закрыть.
## В коопе не открывается, чтобы не замораживать сеть.

const GOLD := Color(0.85, 0.7, 0.3)

var _panel: PanelContainer
var _time_label: Label
var _settings_open := false


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.028, 0.76)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(380, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 0.97)
	style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 20
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)

	var mission := Label.new()
	mission.text = Catalog.mission_title(Game.selected_mission_id)
	mission.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission.add_theme_font_size_override("font_size", 13)
	mission.add_theme_color_override("font_color", Color(0.65, 0.72, 0.8))
	box.add_child(mission)

	_time_label = Label.new()
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_font_size_override("font_size", 12)
	_time_label.add_theme_color_override("font_color", Color(0.5, 0.56, 0.63))
	box.add_child(_time_label)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	box.add_child(spacer)

	box.add_child(_button("Продолжить", _resume, true))
	box.add_child(_button("В лагерь", _to_hub))
	box.add_child(_button("В меню", _to_menu))
	box.add_child(_button("Настройки", _open_settings))
	box.add_child(_button("Выход", func() -> void: get_tree().quit()))

	var hint := Label.new()
	hint.text = "Esc — продолжить"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.5, 0.56, 0.62))
	box.add_child(hint)


func _button(text: String, action: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(1.0, 0.93, 0.8) if primary else Color(0.88, 0.92, 0.96))

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.12, 0.08) if primary else Color(0.08, 0.10, 0.12)
	normal.border_color = GOLD if primary else Color(0.2, 0.23, 0.26)
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(6)
	normal.set_content_margin_all(6)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.18, 0.16, 0.10) if primary else Color(0.12, 0.14, 0.17)
	hover.border_color = GOLD if primary else Color(0.4, 0.45, 0.5)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.1, 0.09, 0.06) if primary else Color(0.06, 0.07, 0.09)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.pressed.connect(action)
	return b


func _process(_delta: float) -> void:
	if not visible:
		return
	var t := int(Game.match_time)
	_time_label.text = "время: %02d:%02d" % [int(t / 60.0), t % 60]


func _input(event: InputEvent) -> void:
	if _settings_open:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode != KEY_ESCAPE:
		return
	if Game.net_mode != "solo":
		return
	if not visible and get_tree().paused:
		return
	visible = not visible
	get_tree().paused = visible
	get_viewport().set_input_as_handled()


func _resume() -> void:
	visible = false
	get_tree().paused = false


## QA/меню: открыть паузу программно.
func open() -> void:
	if Game.net_mode != "solo":
		return
	visible = true
	get_tree().paused = true


func _to_hub() -> void:
	_resume()
	get_tree().change_scene_to_file("res://scenes/world/hub.tscn")


func _open_settings() -> void:
	var ui := SettingsUI.new()
	_settings_open = true
	ui.closed.connect(func() -> void: _settings_open = false)
	add_child(ui)


func _to_menu() -> void:
	_resume()
	Net.leave()
	get_tree().change_scene_to_file("res://menu.tscn")
