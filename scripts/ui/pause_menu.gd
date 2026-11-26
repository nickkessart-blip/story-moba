class_name PauseMenu
extends CanvasLayer
## Пауза в одиночной миссии. Esc — открыть/закрыть.
## В коопе не открывается, чтобы не замораживать сеть.

var _panel: PanelContainer


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.75)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_panel = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.98)
	style.border_color = Color(0.85, 0.7, 0.3, 0.7)
	style.set_border_width_all(2)
	style.set_content_margin_all(20)
	_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_panel)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(280, 0)
	box.add_theme_constant_override("separation", 10)
	_panel.add_child(box)

	var title := Label.new()
	title.text = "ПАУЗА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)

	box.add_child(_button("Продолжить", _resume))
	box.add_child(_button("В лагерь", _to_hub))
	box.add_child(_button("В меню", _to_menu))
	box.add_child(_button("Выход", func() -> void: get_tree().quit()))


func _button(text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 17)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.pressed.connect(action)
	return b


func _input(event: InputEvent) -> void:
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


func _to_hub() -> void:
	_resume()
	get_tree().change_scene_to_file("res://scenes/world/hub.tscn")


func _to_menu() -> void:
	_resume()
	Net.leave()
	get_tree().change_scene_to_file("res://menu.tscn")
