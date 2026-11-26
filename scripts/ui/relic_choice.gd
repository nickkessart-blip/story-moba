class_name RelicChoiceUI
extends CanvasLayer
## Выбор одной из трёх реликвий между этапами. Клавиши 1–3 или клик.

signal chosen(relic: RelicDef)

var _options: Array[RelicDef] = []
var _cards: Array[PanelContainer] = []


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS

	var pool := Catalog.relic_pool()
	pool.shuffle()
	for i in mini(3, pool.size()):
		_options.append(pool[i])

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.03, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 0.97)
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
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "ВЫБЕРИ РЕЛИКВИЮ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.4))
	box.add_child(title)

	var sub := Label.new()
	sub.text = "одна из трёх · действует до конца миссии"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 12)
	sub.add_theme_color_override("font_color", Color(0.55, 0.62, 0.68))
	box.add_child(sub)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	for i in _options.size():
		var card := _make_card(_options[i], i)
		row.add_child(card)
		_cards.append(card)
		card.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_interval(0.06 * float(i))
		tw.tween_property(card, "modulate:a", 1.0, 0.18)


func _make_card(relic: RelicDef, index: int) -> PanelContainer:
	var accent := _accent(relic)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(226, 148)
	card.add_theme_stylebox_override("panel", _card_style(accent, false))

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	card.add_child(box)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)

	var sigil := PanelContainer.new()
	var sigil_style := StyleBoxFlat.new()
	sigil_style.bg_color = Color(accent.r, accent.g, accent.b, 0.16)
	sigil_style.border_color = Color(accent.r, accent.g, accent.b, 0.7)
	sigil_style.set_border_width_all(1)
	sigil_style.set_corner_radius_all(8)
	sigil_style.set_content_margin_all(6)
	sigil.add_theme_stylebox_override("panel", sigil_style)
	head.add_child(sigil)

	var glyph := Label.new()
	glyph.text = _glyph(relic)
	glyph.custom_minimum_size = Vector2(26, 26)
	glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	glyph.add_theme_font_size_override("font_size", 20)
	glyph.add_theme_color_override("font_color", accent)
	sigil.add_child(glyph)

	var title := Label.new()
	title.text = relic.title
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color(1.0, 0.93, 0.8))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)

	var desc := Label.new()
	desc.text = relic.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.max_lines_visible = 3
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color(0.72, 0.78, 0.84))
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(desc)

	var hint := Label.new()
	hint.text = "%d" % (index + 1)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(accent.r, accent.g, accent.b, 0.8))
	box.add_child(hint)

	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_choose.bind(relic))
	btn.mouse_entered.connect(func() -> void: card.add_theme_stylebox_override("panel", _card_style(accent, true)))
	btn.mouse_exited.connect(func() -> void: card.add_theme_stylebox_override("panel", _card_style(accent, false)))
	card.add_child(btn)
	return card


func _card_style(accent: Color, hover: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.12, 0.14) if not hover else Color(0.14, 0.16, 0.19)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.85 if hover else 0.45)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(8)
	style.set_content_margin_all(12)
	if hover:
		style.shadow_color = Color(accent.r, accent.g, accent.b, 0.25)
		style.shadow_size = 10
	return style


func _accent(relic: RelicDef) -> Color:
	match relic.kind:
		RelicDef.Kind.DAMAGE:
			return Color(1.0, 0.55, 0.3)
		RelicDef.Kind.COOLDOWN:
			return Color(0.45, 0.7, 1.0)
		RelicDef.Kind.HEAL:
			return Color(0.45, 0.9, 0.6)
		RelicDef.Kind.DASH_DAMAGE:
			return Color(0.8, 0.55, 1.0)
		_:
			return Color(0.85, 0.7, 0.3)


func _glyph(relic: RelicDef) -> String:
	match relic.kind:
		RelicDef.Kind.DAMAGE:
			return "⚔"
		RelicDef.Kind.COOLDOWN:
			return "⏱"
		RelicDef.Kind.HEAL:
			return "✚"
		RelicDef.Kind.DASH_DAMAGE:
			return "»"
		_:
			return "◆"


func _choose(relic: RelicDef) -> void:
	chosen.emit(relic)
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var index := -1
	match event.keycode:
		KEY_1, KEY_KP_1:
			index = 0
		KEY_2, KEY_KP_2:
			index = 1
		KEY_3, KEY_KP_3:
			index = 2
	if index >= 0 and index < _options.size():
		_choose(_options[index])
		get_viewport().set_input_as_handled()
