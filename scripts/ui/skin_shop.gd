class_name SkinShopUI
extends CanvasLayer
## Магазин скинов героя: портрет, палитры, цена в углях.

signal closed

const COST := 3
const SkinPreviewView := preload("res://scripts/ui/skin_preview.gd")

var _hero_id := ""
var _embers: Label
var _buttons: Array[Button] = []
var _swatches: Array[ColorRect] = []
var _preview: SkinPreviewView
var _preview_caption: Label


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
	UiStyle.apply_container(panel, "stone")
	center.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)

	var portrait_frame := PanelContainer.new()
	UiStyle.apply_container(portrait_frame, "portrait")
	portrait_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait_frame)

	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(210, 210)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.material = UiStyle.paint_material()
	portrait.texture = Portraits.for_hero(_hero_id)
	portrait_frame.add_child(portrait)

	# 3D-превью скина: собственная маленькая сцена, не задевает мир лагеря.
	var preview_frame := PanelContainer.new()
	UiStyle.apply_container(preview_frame, "portrait")
	preview_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(preview_frame)

	var preview_box := VBoxContainer.new()
	preview_box.add_theme_constant_override("separation", 4)
	preview_frame.add_child(preview_box)

	_preview = SkinPreviewView.new()
	preview_box.add_child(_preview)
	_preview.setup(_hero_id, Game.skin_index)

	_preview_caption = Label.new()
	_preview_caption.add_theme_font_size_override("font_size", 11)
	UiStyle.apply_label(_preview_caption, "gold")
	_preview_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview_box.add_child(_preview_caption)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(400, 0)
	box.add_theme_constant_override("separation", 10)
	row.add_child(box)

	var title := Label.new()
	title.text = "СКИНЫ · %s" % Catalog.hero_by_id(_hero_id).display_name
	title.add_theme_font_size_override("font_size", 28)
	UiStyle.apply_label(title, "gold")
	box.add_child(title)

	_embers = Label.new()
	_embers.add_theme_font_size_override("font_size", 14)
	UiStyle.apply_label(_embers, "cool")
	box.add_child(_embers)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	for i in Catalog.skin_count():
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		box.add_child(line)

		var swatch_frame := PanelContainer.new()
		swatch_frame.custom_minimum_size = Vector2(34, 34)
		swatch_frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		swatch_frame.add_theme_stylebox_override("panel",
			UiStyle.slot_tint(Catalog.skin_color(_hero_id, i)))
		line.add_child(swatch_frame)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(26, 26)
		swatch.color = Catalog.skin_color(_hero_id, i)
		swatch_frame.add_child(swatch)
		_swatches.append(swatch)

		var b := Button.new()
		b.custom_minimum_size = Vector2(0, 42)
		b.add_theme_font_size_override("font_size", 16)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick.bind(i))
		line.add_child(b)
		_buttons.append(b)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	box.add_child(footer)

	var hint := Label.new()
	hint.text = "K / Esc — закрыть"
	hint.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(hint, "muted")
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(hint)

	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size = Vector2(170, 40)
	close.add_theme_font_size_override("font_size", 16)
	UiStyle.apply_button(close)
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
	if _preview != null:
		_preview.set_skin(Game.skin_index)
	if _preview_caption != null:
		_preview_caption.text = "Превью · %s" % Catalog.skin_name(_hero_id, Game.skin_index)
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
		b.add_theme_stylebox_override("normal", _button_style(color, equipped, unlocked, "normal"))
		b.add_theme_stylebox_override("hover", _button_style(color, equipped, unlocked, "hover"))
		b.add_theme_stylebox_override("pressed", _button_style(color, equipped, unlocked, "pressed"))
		b.add_theme_stylebox_override("focus", _button_style(color, equipped, unlocked, "focus"))
		var font_col: Color = UiStyle.GOLD_BRIGHT if equipped else (UiStyle.WARM_WHITE if unlocked else UiStyle.MUTED)
		b.add_theme_color_override("font_color", font_col)
		b.add_theme_color_override("font_disabled_color", font_col)


func _button_style(color: Color, equipped: bool, unlocked: bool, state: String) -> StyleBox:
	return UiStyle.skin_button(color, equipped, unlocked, state)


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_K:
		_close()
		get_viewport().set_input_as_handled()
