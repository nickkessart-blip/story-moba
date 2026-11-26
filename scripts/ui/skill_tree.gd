class_name SkillTreeUI
extends CanvasLayer

signal closed

var hero: Hero
var _points: Label
var _buttons: Array[Button] = []

const BRANCHES := [
	{"id": "power", "title": "Сила", "desc": "+8% урона"},
	{"id": "guard", "title": "Стойкость", "desc": "+8% HP"},
	{"id": "focus", "title": "Мастерство", "desc": "−6% кулдаунов"},
]


func _ready() -> void:
	layer = 65
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.85)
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
	style.set_content_margin_all(20)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)

	var title := Label.new()
	title.text = "НАВЫКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)

	_points = Label.new()
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_points)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	for branch in BRANCHES:
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(190, 0)
		col.add_theme_constant_override("separation", 8)
		row.add_child(col)

		var name := Label.new()
		name.text = branch["title"]
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
		col.add_child(name)

		var desc := Label.new()
		desc.text = branch["desc"]
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		desc.add_theme_font_size_override("font_size", 12)
		desc.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
		col.add_child(desc)

		for i in 3:
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 34)
			b.pressed.connect(_pick.bind(branch["id"]))
			col.add_child(b)
			_buttons.append(b)

	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size = Vector2(0, 36)
	close.pressed.connect(func() -> void:
		closed.emit()
		queue_free()
	)
	box.add_child(close)
	_refresh()


func _pick(branch: String) -> void:
	if hero != null and hero.apply_skill(branch):
		Sfx.play("click")
		_refresh()


func _refresh() -> void:
	var points := hero.skill_points if hero != null else 0
	_points.text = "Очков: %d" % points
	var index := 0
	for branch in BRANCHES:
		var count := int(hero.skill_counts.get(branch["id"], 0)) if hero != null else 0
		for i in 3:
			var b := _buttons[index]
			b.text = "Уровень %d / 3" % (i + 1)
			b.disabled = points <= 0 or i != count or count >= 3
			index += 1
