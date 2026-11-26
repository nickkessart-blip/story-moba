class_name SkinShopUI
extends CanvasLayer
## Магазин скинов героя: портрет, палитры, цена в углях.

signal closed

const COST := 3
const GOLD := Color(0.85, 0.7, 0.3)

var _hero_id := ""
var _embers: Label
var _buttons: Array[Button] = []
var _swatches: Array[ColorRect] = []


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hero_id = Game.selected_hero_id

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.028, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(700, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 0.97)
	style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 20
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	var portrait_frame := PanelContainer.new()
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.02, 0.035, 0.05, 0.92)
	frame_style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(10)
	frame_style.set_content_margin_all(6)
	portrait_frame.add_theme_stylebox_override("panel", frame_style)
	row.add_child(portrait_frame)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(210, 210)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = Portraits.for_hero(_hero_id)
	portrait_frame.add_child(portrait)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(400, 0)
	box.add_theme_constant_override("separation", 8)
	row.add_child(box)

	var title := Label.new()
	title.text = "СКИНЫ · %s" % Catalog.hero_by_id(_hero_id).display_name
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)

	_embers = Label.new()
	_embers.add_theme_font_size_override("font_size", 13)
	_embers.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	box.add_child(_embers)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	for i in Catalog.skin_count():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		box.add_child(line)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(26, 26)
		swatch.color = Catalog.skin_color(_hero_id, i)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(swatch)
		_swatches.append(swatch)

		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 40)
		b.add_theme_font_size_override("font_size", 15)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick.bind(i))
		line.add_child(b)
		_buttons.append(b)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)

	var hint := Label.new()
	hint.text = "K / Esc — закрыть"
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.5, 0.56, 0.62))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(hint)

	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size = Vector2(160, 36)
	close.add_theme_font_size_override("font_size", 15)
	close.pressed.connect(_close)
	footer.add_child(close)

	_refresh()


func _pick(index: int) -> void:
	if not Progress.skin_unlocked(_hero_id, index):
		if not Progress.unlock_skin(_hero_id, index, COST):
			_refresh()
			return
	Game.skin_index = index
	Progress.set_skin(_hero_id, index)
	Sfx.play("click")
	_refresh()


func _refresh() -> void:
	_embers.text = "Угли: %d   ·   открыть скин: %d" % [Progress.embers(), COST]
	for i in _buttons.size():
		var b := _buttons[i]
		var unlocked := Progress.skin_unlocked(_hero_id, i)
		var equipped := Game.skin_index == i
		var color := Catalog.skin_color(_hero_id, i)
		if equipped:
			b.text = "%s  —  надет" % Catalog.skin_name(_hero_id, i)
		elif unlocked:
			b.text = "%s  —  надеть" % Catalog.skin_name(_hero_id, i)
		else:
			b.text = "%s  —  открыть (%d угля)" % [Catalog.skin_name(_hero_id, i), COST]
		b.add_theme_stylebox_override("normal", _button_style(color, equipped, unlocked, false))
		b.add_theme_stylebox_override("hover", _button_style(color, equipped, unlocked, true))
		b.add_theme_stylebox_override("pressed", _button_style(color, equipped, unlocked, false))
		b.add_theme_color_override("font_color", Color(1.0, 0.93, 0.8) if equipped else (Color(0.9, 0.94, 0.98) if unlocked else Color(0.55, 0.6, 0.66)))


func _button_style(color: Color, equipped: bool, unlocked: bool, hover: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if equipped:
		style.bg_color = Color(color.r, color.g, color.b, 0.20)
		style.border_color = Color(0.85, 0.7, 0.3, 0.9)
	elif unlocked:
		style.bg_color = Color(color.r, color.g, color.b, 0.10 if not hover else 0.18)
		style.border_color = Color(color.r, color.g, color.b, 0.7 if hover else 0.4)
	else:
		style.bg_color = Color(0.07, 0.085, 0.1, 0.85)
		style.border_color = Color(0.2, 0.23, 0.27)
	style.set_border_width_all(2 if equipped else 1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(8)
	if hover and unlocked:
		style.shadow_color = Color(color.r, color.g, color.b, 0.2)
		style.shadow_size = 8
	return style


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_K:
		_close()
		get_viewport().set_input_as_handled()
