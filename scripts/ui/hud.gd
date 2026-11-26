class_name Hud
extends CanvasLayer
## HUD: HP, мана, слоты способностей, таймер, цель этапа, результат.

var player: Hero

var _hp: ProgressBar
var _mana: ProgressBar
var _hp_text: Label
var _mana_text: Label
var _time: Label
var _objective: Label
var _hint: Label
var _level: Label
var _skill: Label
var _xp: ProgressBar
var _slots: Array[Label] = []
var _result: Label
var _toast: Label
var _modifier: Label
var _toast_time := 0.0
var _acc := 0.0


func _ready() -> void:
	layer = 10

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_objective = _make_label(root, Vector2(16, 40), Vector2(640, 26), 16)
	_objective.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_objective.text = ""

	_hint = _make_label(root, Vector2(16, 68), Vector2(700, 22), 14)
	_hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	_hint.text = ""

	_modifier = _make_label(root, Vector2(16, 92), Vector2(700, 22), 14)
	_modifier.add_theme_color_override("font_color", Color(0.9, 0.65, 0.4))
	_modifier.visible = false

	_hp_text = _make_label(root, Vector2(24, 566), Vector2(320, 22), 15)
	_hp = _make_bar(root, Vector2(24, 592), Vector2(300, 20), Color(0.85, 0.28, 0.24))
	_mana_text = _make_label(root, Vector2(24, 618), Vector2(320, 22), 15)
	_mana = _make_bar(root, Vector2(24, 644), Vector2(300, 18), Color(0.35, 0.55, 1.0))
	_level = _make_label(root, Vector2(24, 540), Vector2(220, 22), 15)
	_level.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_skill = _make_label(root, Vector2(250, 540), Vector2(200, 22), 14)
	_skill.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))
	_xp = _make_bar(root, Vector2(24, 668), Vector2(300, 8), Color(0.85, 0.75, 0.3))

	_time = _make_label(root, Vector2(560, 10), Vector2(160, 26), 20)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.text = "00:00"
	var time_caption := _make_label(root, Vector2(560, 36), Vector2(160, 14), 10)
	time_caption.text = "ВРЕМЯ"
	time_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_caption.add_theme_color_override("font_color", Color(0.55, 0.58, 0.62))

	var keys := ["Q", "W", "E", "R"]
	for i in 4:
		var panel := Panel.new()
		panel.position = Vector2(470 + i * 64, 640)
		panel.size = Vector2(56, 56)
		if player != null and i < player.abilities.size():
			var c := player.abilities[i].def.color
			var style := StyleBoxFlat.new()
			style.bg_color = Color(c.r, c.g, c.b, 0.18)
			style.border_color = Color(c.r, c.g, c.b, 0.7)
			style.set_border_width_all(1)
			panel.add_theme_stylebox_override("panel", style)
		root.add_child(panel)

		var key_label := Label.new()
		key_label.text = keys[i]
		key_label.position = Vector2(4, 2)
		key_label.add_theme_font_size_override("font_size", 11)
		key_label.add_theme_color_override("font_color", Color(0.7, 0.72, 0.76))
		panel.add_child(key_label)

		var icon := TextureRect.new()
		if player != null and i < player.abilities.size():
			var ability := player.abilities[i]
			icon.texture = AbilityIcons.for_type(ability.def.cast_type)
			icon.modulate = ability.def.color
		icon.position = Vector2(14, 12)
		icon.size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.visible = icon.texture != null
		panel.add_child(icon)

		var symbol := Label.new()
		symbol.text = _glyph(i)
		symbol.position = Vector2(8, 12)
		symbol.size = Vector2(40, 30)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.add_theme_font_size_override("font_size", 22)
		if player != null and i < player.abilities.size():
			symbol.add_theme_color_override("font_color", player.abilities[i].def.color)
		symbol.visible = icon.texture == null
		panel.add_child(symbol)

		var cd_label := Label.new()
		cd_label.position = Vector2(0, 38)
		cd_label.size = Vector2(56, 16)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.add_theme_font_size_override("font_size", 11)
		panel.add_child(cd_label)
		_slots.append(cd_label)

	_result = _make_label(root, Vector2.ZERO, Vector2.ZERO, 48)
	_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.visible = false

	_toast = _make_label(root, Vector2(340, 104), Vector2(600, 26), 16)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_toast.visible = false

	EventBus.match_ended.connect(_on_match_ended)
	EventBus.encounter_stage.connect(_on_stage)
	EventBus.encounter_hint.connect(_on_hint)
	EventBus.encounter_finished.connect(_on_encounter_finished)
	EventBus.item_equipped.connect(_on_item_equipped)


func _make_label(parent: Control, pos: Vector2, size: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	parent.add_child(l)
	return l


func _make_bar(parent: Control, pos: Vector2, size: Vector2, color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.position = pos
	bar.size = size
	bar.show_percentage = false
	bar.max_value = 1.0
	bar.step = 0.001
	bar.value = 1.0
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.03, 0.04, 0.05, 0.85)
	bg.border_color = Color(0, 0, 0, 0.6)
	bg.set_border_width_all(1)
	bar.add_theme_stylebox_override("background", bg)
	parent.add_child(bar)
	return bar


func _process(delta: float) -> void:
	_acc += delta
	if _acc < 0.1:
		return
	_acc = 0.0

	if _toast_time > 0.0:
		_toast_time -= 0.1
		if _toast_time <= 0.0:
			_toast.visible = false

	if player == null or not is_instance_valid(player):
		return

	_hp.value = player.hp / maxf(player.max_hp, 1.0)
	_mana.value = player.mana / maxf(player.max_mana, 1.0)

	var hero_name := "Hero"
	if player.hero_def:
		hero_name = player.hero_def.display_name
	_hp_text.text = "%s   %d / %d" % [hero_name, int(player.hp), int(player.max_hp)]
	_mana_text.text = "MANA   %d / %d" % [int(player.mana), int(player.max_mana)]
	_level.text = "LVL %d   XP %d / %d" % [player.level, int(player.xp), int(player.xp_to_next)]
	_skill.text = "Очки: %d" % player.skill_points
	_xp.value = maxf(player.xp / maxf(player.xp_to_next, 1.0), 0.02)

	var t := int(Game.match_time)
	_time.text = "%02d:%02d" % [int(t / 60.0), t % 60]

	for i in _slots.size():
		if i < player.abilities.size():
			var ab := player.abilities[i]
			if player.level < ab.def.unlock_level:
				_slots[i].text = "L%d" % ab.def.unlock_level
			elif ab.cooldown_left > 0.05:
				_slots[i].text = "%.1f" % ab.cooldown_left
			else:
				_slots[i].text = ""


func _on_stage(index: int, total: int, title: String) -> void:
	_objective.text = "ЭТАП %d/%d — %s" % [index + 1, total, title]
	_hint.text = ""


func _on_hint(text: String) -> void:
	_hint.text = text


func _glyph(index: int) -> String:
	if player == null or index >= player.abilities.size():
		return "·"
	match player.abilities[index].def.cast_type:
		AbilityDef.CastType.PROJECTILE:
			return "➤"
		AbilityDef.CastType.GROUND_AOE:
			return "◎"
		AbilityDef.CastType.DASH:
			return "»"
		AbilityDef.CastType.SELF:
			return "✦"
		AbilityDef.CastType.TEAM_HEAL:
			return "✚"
		_:
			return "·"


func _on_encounter_finished() -> void:
	_objective.text = "ВСЕ ЭТАПЫ ПРОЙДЕНЫ"


func _on_item_equipped(item: ItemDef) -> void:
	_toast.text = "Экипировано: %s" % item.title
	_toast.visible = true
	_toast_time = 3.0


func set_modifier(text: String) -> void:
	_modifier.text = text
	_modifier.visible = text != ""


func _on_match_ended(winner_team: int) -> void:
	_result.visible = true
	_result.text = "ПОБЕДА" if winner_team == 0 else "ПОРАЖЕНИЕ"
