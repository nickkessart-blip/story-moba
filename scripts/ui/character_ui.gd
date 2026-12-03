class_name CharacterUI
extends CanvasLayer
## Экран персонажа (C): постоянный уровень/XP, статы, экипировка и таланты 3×3.
## Таланты — те же три ветки, что и в T-дереве; тратятся и сохраняются сразу.

signal closed
signal talents_requested

const BRANCHES := [
	{"id": "power", "title": "Сила", "desc": "+8% урона", "color": Color(0.86, 0.71, 0.40), "glyph": "⚔"},
	{"id": "guard", "title": "Стойкость", "desc": "+8% HP", "color": Color(0.58, 0.66, 0.72), "glyph": "◆"},
	{"id": "focus", "title": "Мастерство", "desc": "−6% кулдаунов", "color": Color(0.42, 0.78, 0.82), "glyph": "✦"},
]
const SLOT_KEYS := ["weapon", "armor", "trinket"]
const SLOT_NAMES := {"weapon": "Оружие", "armor": "Броня", "trinket": "Аксессуар"}

var hero: Hero

var _name_label: Label
var _level_label: Label
var _xp_bar: ProgressBar
var _xp_label: Label
var _points_label: Label
var _stats_label: Label
var _equip_box: VBoxContainer
var _buttons: Dictionary = {}
var _pips: Dictionary = {}
var _status: Label


func _ready() -> void:
	layer = 64
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_refresh()


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.010, 0.014, 0.020, 0.90)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 26)
	margin.add_theme_constant_override("margin_right", 26)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	box.add_child(header)

	var title := Label.new()
	title.text = "ПЕРСОНАЖ"
	title.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_label(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 18)
	UiStyle.apply_label(_name_label, "body")
	_name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_name_label)

	_level_label = Label.new()
	_level_label.add_theme_font_size_override("font_size", 16)
	UiStyle.apply_label(_level_label, "cool")
	_level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_level_label)

	_points_label = Label.new()
	_points_label.add_theme_font_size_override("font_size", 16)
	UiStyle.apply_label(_points_label, "gold")
	_points_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_points_label)

	var close := Button.new()
	close.text = "Закрыть"
	close.custom_minimum_size = Vector2(104, 34)
	close.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_button(close)
	close.pressed.connect(_close)
	header.add_child(close)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.26)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(main)

	main.add_child(_build_stats_panel())
	main.add_child(_build_talents_panel())
	main.add_child(_build_equipment_panel())

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_status, "muted")
	box.add_child(_status)


func _panel(min_size: Vector2) -> VBoxContainer:
	var panel := PanelContainer.new()
	UiStyle.apply_container(panel, "stone")
	panel.custom_minimum_size = min_size
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)
	return vb


func _section(vb: VBoxContainer, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(label, "muted")
	vb.add_child(label)
	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.18)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)


func _build_stats_panel() -> Control:
	var vb := _panel(Vector2(300, 0))

	var head := Label.new()
	head.text = "ХАРАКТЕРИСТИКИ"
	head.add_theme_font_size_override("font_size", 16)
	UiStyle.apply_label(head, "body")
	vb.add_child(head)

	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(0, 18)
	_xp_bar.max_value = 100.0
	_xp_bar.show_percentage = false
	UiStyle.apply_bar(_xp_bar, UiStyle.XP)
	vb.add_child(_xp_bar)

	_xp_label = Label.new()
	_xp_label.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_xp_label, "cool")
	vb.add_child(_xp_label)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.18)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 14)
	_stats_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_stats_label, "body")
	_stats_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_stats_label)

	var hint := Label.new()
	hint.text = "Уровень, опыт и таланты сохраняются\nмежду миссиями."
	hint.add_theme_font_size_override("font_size", 11)
	UiStyle.apply_label(hint, "muted")
	vb.add_child(hint)
	return _panel_root(vb)


## PanelContainer -> VBoxContainer: вернуть сам PanelContainer (родителя VBox).
func _panel_root(vb: VBoxContainer) -> Control:
	return vb.get_parent() as Control


func _build_talents_panel() -> Control:
	var vb := _panel(Vector2(0, 0))
	(vb.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var hero_id := ""
	if hero != null and hero.hero_def != null:
		hero_id = String(hero.hero_def.id)
	if not Catalog.talents_for(hero_id).is_empty():
		var head_t := Label.new()
		head_t.text = "ТАЛАНТЫ 3×3"
		head_t.add_theme_font_size_override("font_size", 16)
		UiStyle.apply_label(head_t, "body")
		vb.add_child(head_t)
		var note := Label.new()
		note.text = "У этого героя таланты открываются отдельным экраном: 3 ряда × 3, один выбор на ряд. Уровни 3 / 6 / 9."
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		note.add_theme_font_size_override("font_size", 13)
		UiStyle.apply_label(note, "cool")
		vb.add_child(note)
		var open := Button.new()
		open.text = "Открыть таланты (T)"
		open.custom_minimum_size = Vector2(0, 42)
		open.add_theme_font_size_override("font_size", 15)
		UiStyle.apply_button(open, true)
		open.pressed.connect(func() -> void:
			talents_requested.emit()
			_close()
		)
		vb.add_child(open)
		return _panel_root(vb)

	var head := Label.new()
	head.text = "ТАЛАНТЫ 3×3"
	head.add_theme_font_size_override("font_size", 16)
	UiStyle.apply_label(head, "body")
	vb.add_child(head)

	var sub := Label.new()
	sub.text = "Одно очко за уровень. Ранги открываются по порядку в каждой ветке."
	sub.add_theme_font_size_override("font_size", 11)
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(sub, "muted")
	vb.add_child(sub)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(row)

	for branch in BRANCHES:
		var color: Color = branch["color"]
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 6)
		row.add_child(col)

		var head_row := HBoxContainer.new()
		head_row.add_theme_constant_override("separation", 6)
		col.add_child(head_row)

		var glyph := Label.new()
		glyph.text = branch["glyph"]
		glyph.add_theme_font_size_override("font_size", 18)
		glyph.add_theme_color_override("font_color", color)
		UiStyle.apply_label(glyph, "body")
		head_row.add_child(glyph)

		var name_label := Label.new()
		name_label.text = branch["title"]
		name_label.add_theme_font_size_override("font_size", 15)
		name_label.add_theme_color_override("font_color", color)
		UiStyle.apply_label(name_label, "body")
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head_row.add_child(name_label)

		var desc := Label.new()
		desc.text = branch["desc"]
		desc.add_theme_font_size_override("font_size", 11)
		UiStyle.apply_label(desc, "cool")
		col.add_child(desc)

		var pips := Label.new()
		pips.add_theme_font_size_override("font_size", 14)
		pips.add_theme_color_override("font_color", color)
		UiStyle.apply_label(pips, "body")
		col.add_child(pips)
		_pips[branch["id"]] = pips

		var buttons: Array[Button] = []
		for i in 3:
			var b := Button.new()
			b.custom_minimum_size = Vector2(0, 46)
			b.add_theme_font_size_override("font_size", 12)
			b.pressed.connect(_pick.bind(String(branch["id"])))
			col.add_child(b)
			buttons.append(b)
		_buttons[branch["id"]] = buttons
	return _panel_root(vb)


func _build_equipment_panel() -> Control:
	var vb := _panel(Vector2(290, 0))
	_section(vb, "ЭКИПИРОВКА")

	_equip_box = VBoxContainer.new()
	_equip_box.add_theme_constant_override("separation", 8)
	_equip_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_equip_box)

	var hint := Label.new()
	hint.text = "I — инвентарь\nK — скины (в лагере)\nC / Esc — закрыть"
	hint.add_theme_font_size_override("font_size", 11)
	UiStyle.apply_label(hint, "muted")
	vb.add_child(hint)
	return _panel_root(vb)


func _pick(branch: String) -> void:
	if hero == null or not is_instance_valid(hero):
		return
	if hero.apply_skill(branch):
		Sfx.play("click")
		_refresh()


func _refresh() -> void:
	if hero == null or not is_instance_valid(hero):
		_name_label.text = "Герой"
		_level_label.text = ""
		_points_label.text = ""
		return

	var display := "Герой"
	var hero_id := ""
	if hero.hero_def != null:
		display = hero.hero_def.display_name
		hero_id = String(hero.hero_def.id)
	_name_label.text = display
	_level_label.text = "ур. %d / %d" % [hero.level, Hero.MAX_LEVEL]
	if not Catalog.talents_for(String(hero.hero_def.id) if hero.hero_def != null else "").is_empty():
		_points_label.text = "Таланты: T"
		_points_label.add_theme_color_override("font_color", UiStyle.CYAN)
	else:
		_points_label.text = "Очков: %d" % hero.skill_points
		_points_label.add_theme_color_override("font_color", UiStyle.GOLD if hero.skill_points > 0 else UiStyle.MUTED)

	var at_max := hero.level >= Hero.MAX_LEVEL
	_xp_bar.value = 100.0 if at_max else clampf(hero.xp / maxf(hero.xp_to_next, 1.0), 0.0, 1.0) * 100.0
	_xp_label.text = "МАКС. УРОВЕНЬ" if at_max else "XP %d / %d · до уровня %d" % [
		int(hero.xp), int(hero.xp_to_next), hero.level + 1,
	]

	var cd := hero.cooldown_scale * hero.item_cooldown * hero.skill_cooldown
	var heal := hero.heal_mult * hero.item_heal
	_stats_label.text = "\n".join([
		"HP:  %d" % int(hero.max_hp),
		"Мана:  %d" % int(hero.max_mana),
		"Атака:  %d" % int(hero.attack_damage),
		"Сила способностей:  ×%.2f" % hero.ability_power(),
		"Кулдауны:  ×%.2f" % cd,
		"Лечение:  ×%.2f" % heal,
		"Скорость:  %.1f" % hero.move_speed,
		"",
		"Таланты — урон:  +%d%%" % roundi((hero.skill_damage - 1.0) * 100.0),
		"Таланты — HP:  +%d%%" % roundi((hero.skill_hp - 1.0) * 100.0),
		"Таланты — снижение КД:  %d%%" % roundi((1.0 - hero.skill_cooldown) * 100.0),
	])
	if hero_id != "":
		_status.text = "Скин: %s · таланты и уровень сохранены в профиле" % Catalog.skin_name(hero_id, Game.skin_index)
	else:
		_status.text = ""

	_refresh_talents()
	_refresh_equipment()


func _refresh_talents() -> void:
	var points := hero.skill_points if hero != null and is_instance_valid(hero) else 0
	for branch in BRANCHES:
		var id := String(branch["id"])
		var color: Color = branch["color"]
		var count := int(hero.skill_counts.get(id, 0)) if hero != null and is_instance_valid(hero) else 0
		var buttons: Array = _buttons.get(id, [])
		var pips := _pips.get(id) as Label
		if pips != null:
			var pip_text := ""
			for i in 3:
				pip_text += "● " if i < count else "○ "
			pips.text = pip_text.strip_edges()

		for i in buttons.size():
			var b := buttons[i] as Button
			var done := i < count
			var next := i == count
			var can := next and points > 0 and count < 3
			var effect := String(branch["desc"])
			var rank: String = ["I", "II", "III"][mini(i, 2)]
			if done:
				b.text = "✓ %s · %s" % [rank, effect]
			elif can:
				b.text = "＋ %s · %s" % [rank, effect]
			else:
				b.text = "%s · %s" % [rank, effect]
			b.disabled = not can
			b.add_theme_stylebox_override("normal", UiStyle.node_slot(color, done, can))
			b.add_theme_stylebox_override("hover", UiStyle.node_slot(color, done, can, true))
			b.add_theme_stylebox_override("pressed", UiStyle.node_slot(color, done, false))
			b.add_theme_stylebox_override("disabled", UiStyle.node_slot(color, done, false))
			b.add_theme_stylebox_override("focus", UiStyle.node_slot(color, done, can, true))
			var font_col: Color = color if can else (UiStyle.WARM_WHITE if done else UiStyle.MUTED)
			b.add_theme_color_override("font_color", font_col)
			b.add_theme_color_override("font_disabled_color", font_col)


func _refresh_equipment() -> void:
	for child in _equip_box.get_children():
		child.queue_free()
	for key in SLOT_KEYS:
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		_equip_box.add_child(row)

		var slot_label := Label.new()
		slot_label.text = String(SLOT_NAMES.get(key, key)).to_upper()
		slot_label.add_theme_font_size_override("font_size", 11)
		UiStyle.apply_label(slot_label, "muted")
		row.add_child(slot_label)

		var inst = Inventory.equipped().get(key)
		var def: ItemDef = Inventory.def_of(inst) if inst != null else null
		var item_label := Label.new()
		item_label.text = def.title if def != null else "— пусто —"
		item_label.add_theme_font_size_override("font_size", 14)
		UiStyle.apply_label(item_label, "body")
		if def != null:
			item_label.add_theme_color_override("font_color", Inventory.rarity_color(int(def.rarity)))
		else:
			item_label.add_theme_color_override("font_color", UiStyle.MUTED)
		row.add_child(item_label)

		if def != null and def.description != "":
			var desc := Label.new()
			desc.text = def.description
			desc.add_theme_font_size_override("font_size", 11)
			UiStyle.apply_label(desc, "cool")
			row.add_child(desc)


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_T and hero != null and hero.hero_def != null \
			and not Catalog.talents_for(String(hero.hero_def.id)).is_empty():
		talents_requested.emit()
		_close()
		get_viewport().set_input_as_handled()
		return
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_C or event.keycode == KEY_T:
		_close()
		get_viewport().set_input_as_handled()
