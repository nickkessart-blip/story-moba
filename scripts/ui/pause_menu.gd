class_name PauseMenu
extends CanvasLayer
## Пауза в одиночной миссии. Esc — открыть/закрыть.
## В коопе не открывается, чтобы не замораживать сеть.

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
	UiStyle.apply_container(_panel, "stone")
	center.add_child(_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	UiStyle.apply_label(title, "gold")
	box.add_child(title)

	var mission := Label.new()
	mission.text = Catalog.mission_title(Game.selected_mission_id)
	mission.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mission.add_theme_font_size_override("font_size", 14)
	UiStyle.apply_label(mission, "cool")
	box.add_child(mission)

	_time_label = Label.new()
	_time_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time_label.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(_time_label, "muted")
	box.add_child(_time_label)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	box.add_child(spacer)

	box.add_child(_button("Продолжить", _resume, true, "ui_resume.png"))
	box.add_child(_button("В лагерь", _to_hub, false, "ui_hub.png"))
	box.add_child(_button("В меню", _to_menu, false, "ui_menu.png"))
	box.add_child(_button("Настройки", _open_settings, false, "ui_settings.png"))
	box.add_child(_button("Выход", func() -> void: get_tree().quit(), false, "ui_quit.png"))

	var hint := Label.new()
	hint.text = "Esc — продолжить"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(hint, "muted")
	box.add_child(hint)


func _button(text: String, action: Callable, primary := false, icon := "") -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 18)
	if icon != "":
		b.icon = UiStyle.icon(icon)
		b.add_theme_constant_override("icon_max_width", 20)
		b.add_theme_constant_override("h_separation", 8)
	UiStyle.apply_button(b, primary)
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
