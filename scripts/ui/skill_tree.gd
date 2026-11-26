class_name SkillTreeUI
extends CanvasLayer
## Ветка навыков 3×3: 1 очко за уровень, три ветки по три узла.
## T/Esc — закрыть. Автопауза ставится вызывающим кодом.

signal closed

var hero: Hero
var _points: Label
var _buttons: Array[Button] = []
var _pips: Array[Label] = []

const BRANCHES := [
	{"id": "power", "title": "Сила", "desc": "+8% урона", "color": Color(1.0, 0.52, 0.3), "glyph": "⚔"},
	{"id": "guard", "title": "Стойкость", "desc": "+8% HP", "color": Color(0.45, 0.7, 1.0), "glyph": "◆"},
	{"id": "focus", "title": "Мастерство", "desc": "−6% кулдаунов", "color": Color(0.5, 0.9, 0.6), "glyph": "✦"},
]


func _ready() -> void:
	layer = 65
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.028, 0.84)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(740, 0)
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

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)

	var title := Label.new()
	title.text = "НАВЫКИ"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(0.85, 0.7, 0.3))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var hero_name := Label.new()
	hero_name.text = "%s · ур. %d" % [
		hero.hero_def.display_name if hero != null and hero.hero_def != null else "Герой",
		hero.level if hero != null else 1,
	]
	hero_name.add_theme_font_size_override("font_size", 14)
	hero_name.add_theme_color_override("font_color", Color(0.7, 0.76, 0.83))
	hero_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(hero_name)

	_points = Label.new()
	_points.add_theme_font_size_override("font_size", 16)
	_points.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_points)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var subtitle := Label.new()
	subtitle.text = "Одно очко за уровень. Узлы открываются по порядку в каждой ветке."
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.55, 0.62, 0.69))
	box.add_child(subtitle)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)

	for branch in BRANCHES:
		var color: Color = branch["color"]
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(226, 0)
		col.add_theme_constant_override("separation", 6)
		row.add_child(col)

		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 8)
		col.add_child(head)

		var glyph := Label.new()
		glyph.text = branch["glyph"]
		glyph.add_theme_font_size_override("font_size", 20)
		glyph.add_theme_color_override("font_color", color)
		head.add_child(glyph)

		var name := Label.new()
		name.text = branch["title"]
		name.add_theme_font_size_override("font_size", 18)
		name.add_theme_color_override("font_color", color)
		name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(name)

		var desc := Label.new()
		desc.text = branch["desc"]
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.6, 0.66, 0.72))
		col.add_child(desc)

		var pips := Label.new()
		pips.add_theme_font_size_override("font_size", 16)
		pips.add_theme_color_override("font_color", color)
		col.add_child(pips)
		_pips.append(pips)

		for i in 3:
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 40)
			b.add_theme_font_size_override("font_size", 14)
			b.pressed.connect(_pick.bind(branch["id"]))
			col.add_child(b)
			_buttons.append(b)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)

	var hint := Label.new()
	hint.text = "T / Esc — закрыть"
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


func _pick(branch: String) -> void:
	if hero != null and hero.apply_skill(branch):
		Sfx.play("click")
		_refresh()


func _refresh() -> void:
	var points := hero.skill_points if hero != null else 0
	_points.text = "Очков: %d" % points
	_points.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45) if points > 0 else Color(0.62, 0.66, 0.72))

	var index := 0
	for bi in BRANCHES.size():
		var branch: Dictionary = BRANCHES[bi]
		var color: Color = branch["color"]
		var count := int(hero.skill_counts.get(branch["id"], 0)) if hero != null else 0
		var pip := ""
		for i in 3:
			pip += "● " if i < count else "○ "
		_pips[bi].text = pip.strip_edges()

		for i in 3:
			var b := _buttons[index]
			var done := i < count
			var next := i == count
			var can := next and points > 0 and count < 3
			if done:
				b.text = "✓  Уровень %d" % (i + 1)
			elif can:
				b.text = "＋  Уровень %d" % (i + 1)
			else:
				b.text = "Уровень %d" % (i + 1)
			b.disabled = not can
			b.add_theme_stylebox_override("normal", _node_style(color, done, can))
			b.add_theme_stylebox_override("hover", _node_style(color, done, can, true))
			b.add_theme_stylebox_override("pressed", _node_style(color, done, false))
			b.add_theme_stylebox_override("disabled", _node_style(color, done, false))
			b.add_theme_color_override("font_color", color if can else (Color(0.82, 0.87, 0.9) if done else Color(0.45, 0.5, 0.56)))
			index += 1


func _node_style(color: Color, done: bool, can: bool, hover := false) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	if done:
		style.bg_color = Color(color.r, color.g, color.b, 0.16)
		style.border_color = Color(color.r, color.g, color.b, 0.55)
	elif can:
		style.bg_color = Color(color.r, color.g, color.b, 0.12 if not hover else 0.22)
		style.border_color = Color(color.r, color.g, color.b, 0.9 if hover else 0.65)
	else:
		style.bg_color = Color(0.06, 0.075, 0.09, 0.8)
		style.border_color = Color(0.16, 0.19, 0.22)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(6)
	return style


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_T:
		_close()
		get_viewport().set_input_as_handled()
