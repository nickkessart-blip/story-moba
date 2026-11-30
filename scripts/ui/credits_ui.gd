class_name CreditsUI
extends CanvasLayer
## Экран «Авторы»: команда проекта, движок и атрибуция CC0-ассетов.
## Оформление — тот же UiStyle, что у меню, хаба и настроек.

signal closed

const BG := "res://assets/ui/menu_keyart.jpg"


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS

	if ResourceLoader.exists(BG):
		var art := TextureRect.new()
		art.texture = load(BG)
		art.material = UiStyle.paint_material()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.modulate = Color(0.50, 0.56, 0.68)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.028, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	UiStyle.apply_container(panel, "stone")
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "АВТОРЫ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 32)
	UiStyle.apply_label(title, "gold")
	box.add_child(title)

	var sub := Label.new()
	sub.text = "STORY MOBA · команда и сторонние материалы"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(sub, "cool")
	box.add_child(sub)

	box.add_child(_rule())

	box.add_child(_section("КОМАНДА"))
	box.add_child(_entry("Story MOBA", "дизайн, код, сборка, оригинальная графика и звук", ""))
	box.add_child(_entry("nickkessart-blip", "автор проекта · репозиторий",
		"https://github.com/nickkessart-blip"))
	box.add_child(_entry("Godot Engine 4.7.2", "движок · MIT", "https://godotengine.org"))

	box.add_child(_rule())
	box.add_child(_section("CC0-АССЕТЫ"))
	box.add_child(_entry("Quaternius", "Universal Base Characters, UAL · CC0 1.0",
		"https://quaternius.com"))
	box.add_child(_entry("KayKit / Kay Lousberg", "набор оружия · CC0 1.0", "https://kaylousberg.itch.io"))
	box.add_child(_entry("Kenney", "3D, UI и звуковые наборы · CC0 1.0", "https://kenney.nl/assets"))

	var note := Label.new()
	note.text = "CC0 не требует указания авторства; мы указываем его добровольно.\n" \
		+ "Фон меню и музыка — оригинальные материалы проекта."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(note, "muted")
	box.add_child(note)

	box.add_child(_rule())

	var back := Button.new()
	back.text = "Назад"
	back.custom_minimum_size = Vector2(0, 40)
	back.add_theme_font_size_override("font_size", 17)
	UiStyle.apply_button(back)
	back.pressed.connect(_close)
	box.add_child(back)

	var hint := Label.new()
	hint.text = "Esc — назад"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(hint, "muted")
	box.add_child(hint)


func _rule() -> ColorRect:
	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.26)
	rule.custom_minimum_size = Vector2(0, 1)
	return rule


func _section(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(label, "cool")
	return label


func _entry(who: String, detail: String, url: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)

	var name := Label.new()
	name.text = who
	name.custom_minimum_size = Vector2(190, 0)
	name.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_label(name, "body")
	row.add_child(name)

	var what := Label.new()
	what.text = detail
	what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	what.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(what, "cool")
	row.add_child(what)

	if url != "":
		var link := LinkButton.new()
		link.text = url.replace("https://", "")
		link.uri = url
		link.add_theme_font_size_override("font_size", 12)
		link.add_theme_color_override("font_color", UiStyle.CYAN)
		link.add_theme_color_override("font_hover_color", UiStyle.GOLD_BRIGHT)
		link.pressed.connect(func() -> void: OS.shell_open(url))
		row.add_child(link)
	return row


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
