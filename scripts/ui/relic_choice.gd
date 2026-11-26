class_name RelicChoiceUI
extends CanvasLayer
## Выбор одной из трёх реликвий между этапами.

signal chosen(relic: RelicDef)

var _options: Array[RelicDef] = []


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS

	var pool := Catalog.relic_pool()
	pool.shuffle()
	for i in mini(3, pool.size()):
		_options.append(pool[i])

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
	title.text = "ВЫБЕРИ РЕЛИКВИЮ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)

	for relic in _options:
		var card := Button.new()
		card.custom_minimum_size = Vector2(220, 120)
		card.text = "%s\n%s" % [relic.title, relic.description]
		card.add_theme_font_size_override("font_size", 14)
		card.pressed.connect(_choose.bind(relic))
		row.add_child(card)


func _choose(relic: RelicDef) -> void:
	chosen.emit(relic)
	queue_free()
