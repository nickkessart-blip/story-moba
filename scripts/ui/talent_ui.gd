class_name TalentUI
extends CanvasLayer
## HotS-таланты героя: 3 ряда × 3, один выбор на ряд. Уровни 3 / 6 / 9.

signal closed

const TIER_LEVELS := [3, 6, 9]
const TIER_COLORS := [
	Color(0.86, 0.70, 0.40),
	Color(0.42, 0.80, 0.84),
	Color(0.62, 0.48, 0.98),
]

var hero: Hero

var _points: Label
var _cards: Dictionary = {}
var _card_text: Dictionary = {}


func _ready() -> void:
	layer = 66
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.008, 0.012, 0.018, 0.92)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	box.add_child(header)

	var title := Label.new()
	title.text = "ТАЛАНТЫ"
	title.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_label(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	var name_label := Label.new()
	name_label.add_theme_font_size_override("font_size", 18)
	UiStyle.apply_label(name_label, "body")
	if hero != null and hero.hero_def != null:
		name_label.text = "%s · ур. %d" % [hero.hero_def.display_name, hero.level]
	header.add_child(name_label)

	_points = Label.new()
	_points.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_label(_points, "cool")
	_points.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_points)

	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size = Vector2(104, 34)
	close.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_button(close)
	close.pressed.connect(_close)
	header.add_child(close)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var hint := Label.new()
	hint.text = "Один талант на ряд. Ряды открываются на уровнях 3 / 6 / 9. Таланты меняют поведение, а не только цифры."
	hint.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(hint, "muted")
	box.add_child(hint)

	for tier in 3:
		var row_box := VBoxContainer.new()
		row_box.add_theme_constant_override("separation", 6)
		box.add_child(row_box)

		var row_head := HBoxContainer.new()
		row_head.add_theme_constant_override("separation", 10)
		row_box.add_child(row_head)
		var tier_label := Label.new()
		tier_label.text = "РЯД %d · УРОВЕНЬ %d" % [tier + 1, TIER_LEVELS[tier]]
		tier_label.add_theme_font_size_override("font_size", 13)
		tier_label.add_theme_color_override("font_color", TIER_COLORS[tier])
		UiStyle.apply_label(tier_label, "body")
		row_head.add_child(tier_label)

		var cards := HBoxContainer.new()
		cards.add_theme_constant_override("separation", 10)
		row_box.add_child(cards)
		_cards[tier + 1] = {}
		for choice in _choices(tier + 1):
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 92)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.add_theme_font_size_override("font_size", 12)
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
			b.text = "%s\n%s" % [choice.title, choice.description]
			b.tooltip_text = choice.description
			b.pressed.connect(_pick.bind(tier + 1, choice.id))
			cards.add_child(b)
			(_cards[tier + 1] as Dictionary)[choice.id] = b
			_card_text[choice.id] = b.text


func _choices(tier: int) -> Array[TalentDef]:
	if hero == null or hero.hero_def == null:
		return []
	return hero.talent_choices_for(tier)


func _pick(tier: int, id: String) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if hero.pick_talent(tier, id):
		Sfx.play("click")
		_refresh()


func _refresh() -> void:
	if hero == null or not is_instance_valid(hero):
		return
	_points.text = "Выбрано: %d / 3" % hero.talent_picks.size()
	for tier in [1, 2, 3]:
		var unlocked: bool = int(tier) <= hero.talent_tier_unlocked()
		var picked := String(hero.talent_picks.get(tier, ""))
		var color: Color = TIER_COLORS[int(tier) - 1]
		for id in (_cards[tier] as Dictionary).keys():
			var b := _cards[tier][id] as Button
			if b == null:
				continue
			var done: bool = picked == String(id)
			var can: bool = unlocked and picked == ""
			b.disabled = not (done or can)
			b.add_theme_stylebox_override("normal", UiStyle.node_slot(color, done, can))
			b.add_theme_stylebox_override("hover", UiStyle.node_slot(color, done, can, true))
			b.add_theme_stylebox_override("pressed", UiStyle.node_slot(color, done, false))
			b.add_theme_stylebox_override("disabled", UiStyle.node_slot(color, done, false))
			b.add_theme_stylebox_override("focus", UiStyle.node_slot(color, done, can, true))
			b.add_theme_color_override("font_color", color if (done or can) else UiStyle.MUTED)
			b.add_theme_color_override("font_disabled_color", color if done else UiStyle.MUTED)
			b.text = ("✓ " if done else "") + String(_card_text.get(id, ""))
			if not unlocked:
				b.tooltip_text = "Откроется на уровне %d" % TIER_LEVELS[tier - 1]


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_T:
		_close()
		get_viewport().set_input_as_handled()
