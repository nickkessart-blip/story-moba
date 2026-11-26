class_name SkinShopUI
extends CanvasLayer

signal closed

var _hero_id := ""
var _embers: Label
var _buttons: Array[Button] = []

const COST := 3


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_hero_id = Game.selected_hero_id

	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.9)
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

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(180, 180)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.texture = Portraits.for_hero(_hero_id)
	row.add_child(portrait)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 10)
	row.add_child(box)

	var title := Label.new()
	title.text = "СКИНЫ: %s" % Catalog.hero_by_id(_hero_id).display_name
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)

	_embers = Label.new()
	_embers.add_theme_font_size_override("font_size", 14)
	_embers.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	box.add_child(_embers)

	for i in Catalog.skin_count():
		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 38)
		b.pressed.connect(_pick.bind(i))
		box.add_child(b)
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
		if equipped:
			b.text = "%s — надет" % Catalog.skin_name(_hero_id, i)
		elif unlocked:
			b.text = "%s — надеть" % Catalog.skin_name(_hero_id, i)
		else:
			b.text = "%s — открыть (%d угля)" % [Catalog.skin_name(_hero_id, i), COST]
