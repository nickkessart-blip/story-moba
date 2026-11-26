class_name Hud
extends CanvasLayer
## HUD: HP, мана, слоты способностей, таймер, цель этапа, результат.
## Оформление: скруглённые панели, мягкое свечение полос, красная виньетка
## при низком HP и верхняя полоса босса. Игровая логика не меняется.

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
var _slot_fills: Array[ColorRect] = []
var _slot_ready: Array[ColorRect] = []
var _result: Label
var _toast: Label
var _modifier: Label
var _toast_time := 0.0
var _acc := 0.0
var _summary: Control
var _summary_panel: PanelContainer
var _summary_title: Label
var _summary_sub: Label
var _summary_stats: Label
var _summary_hint: Label
var _best_before := 0.0
var _minimap: Minimap
var _ui_time := 0.0

var _danger: TextureRect
var _danger_alpha := 0.0
var _boss_root: Control
var _boss_name: Label
var _boss_bar: ProgressBar
var _boss: Unit
var _boss_scan := 0.0


func _ready() -> void:
	layer = 10

	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Виньетка при низком HP — под остальным HUD, но поверх 3D.
	_danger = TextureRect.new()
	_danger.texture = EnvKit.gradient_vignette(Color(0.0, 0.0, 0.0, 0.0), Color(0.60, 0.02, 0.04, 0.80))
	_danger.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_danger.stretch_mode = TextureRect.STRETCH_SCALE
	_danger.modulate.a = 0.0
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_danger)
	_danger.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Панели-подложки.
	_panel(root, Vector2(10, 8), Vector2(405, 118), Color(0.015, 0.025, 0.038, 0.52))
	_panel(root, Vector2(552, 6), Vector2(176, 52), Color(0.015, 0.025, 0.038, 0.58))
	_panel(root, Vector2(14, 526), Vector2(334, 166), Color(0.015, 0.025, 0.038, 0.58))
	_panel(root, Vector2(456, 624), Vector2(280, 80), Color(0.015, 0.025, 0.038, 0.52))

	_objective = _make_label(root, Vector2(16, 40), Vector2(392, 26), 16)
	_objective.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_objective.text = ""

	_hint = _make_label(root, Vector2(16, 68), Vector2(392, 36), 13)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
	_hint.text = ""

	_modifier = _make_label(root, Vector2(16, 104), Vector2(392, 20), 12)
	_modifier.add_theme_color_override("font_color", Color(0.9, 0.65, 0.4))
	_modifier.visible = false

	_level = _make_label(root, Vector2(24, 540), Vector2(300, 22), 15)
	_level.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_skill = _make_label(root, Vector2(214, 540), Vector2(130, 22), 13)
	_skill.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95))

	_hp_text = _make_label(root, Vector2(24, 566), Vector2(320, 22), 15)
	_hp = _make_bar(root, Vector2(24, 590), Vector2(300, 20), Color(0.82, 0.25, 0.21))
	_mana_text = _make_label(root, Vector2(24, 616), Vector2(320, 22), 14)
	_mana = _make_bar(root, Vector2(24, 640), Vector2(300, 16), Color(0.30, 0.52, 1.0))
	_xp = _make_bar(root, Vector2(24, 666), Vector2(300, 7), Color(0.85, 0.72, 0.28))

	_time = _make_label(root, Vector2(560, 10), Vector2(160, 28), 21)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.text = "00:00"
	var time_caption := _make_label(root, Vector2(560, 37), Vector2(160, 14), 10)
	time_caption.text = "ВРЕМЯ"
	time_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	time_caption.add_theme_color_override("font_color", Color(0.6, 0.63, 0.68))

	var keys := ["Q", "W", "E", "R"]
	for i in 4:
		var panel := Panel.new()
		panel.position = Vector2(470 + i * 64, 640)
		panel.size = Vector2(56, 56)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var able_color := Color(0.55, 0.7, 0.9)
		if player != null and i < player.abilities.size():
			able_color = player.abilities[i].def.color
		var style := StyleBoxFlat.new()
		style.bg_color = Color(able_color.r, able_color.g, able_color.b, 0.16)
		style.border_color = Color(able_color.r, able_color.g, able_color.b, 0.72)
		style.set_border_width_all(1)
		style.set_corner_radius_all(6)
		style.shadow_color = Color(able_color.r, able_color.g, able_color.b, 0.18)
		style.shadow_size = 3
		panel.add_theme_stylebox_override("panel", style)
		root.add_child(panel)

		# Вертикальная заливка кулдауна: растёт сверху вниз.
		var fill := ColorRect.new()
		fill.color = Color(0.01, 0.015, 0.025, 0.72)
		fill.position = Vector2(1, 1)
		fill.size = Vector2(54, 0)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.visible = false
		panel.add_child(fill)
		_slot_fills.append(fill)

		var key_label := Label.new()
		key_label.text = keys[i]
		key_label.position = Vector2(4, 2)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = icon.texture != null
		panel.add_child(icon)

		var symbol := Label.new()
		symbol.text = _glyph(i)
		symbol.position = Vector2(8, 12)
		symbol.size = Vector2(40, 30)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		symbol.add_theme_font_size_override("font_size", 22)
		symbol.add_theme_color_override("font_color", able_color)
		symbol.visible = icon.texture == null
		panel.add_child(symbol)

		var cd_label := Label.new()
		cd_label.position = Vector2(0, 38)
		cd_label.size = Vector2(56, 16)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_label.add_theme_font_size_override("font_size", 11)
		cd_label.add_theme_color_override("font_color", Color(0.95, 0.95, 0.98))
		cd_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		cd_label.add_theme_constant_override("shadow_offset_x", 1)
		cd_label.add_theme_constant_override("shadow_offset_y", 1)
		panel.add_child(cd_label)
		_slots.append(cd_label)

		var ready_line := ColorRect.new()
		ready_line.color = Color(able_color.r, able_color.g, able_color.b, 0.95)
		ready_line.position = Vector2(2, 53)
		ready_line.size = Vector2(52, 2)
		ready_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ready_line.visible = false
		panel.add_child(ready_line)
		_slot_ready.append(ready_line)

	_build_boss_bar(root)

	_result = _make_label(root, Vector2.ZERO, Vector2.ZERO, 48)
	_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.visible = false

	_toast = _make_label(root, Vector2(340, 132), Vector2(600, 26), 16)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	_toast.visible = false

	_build_summary(root)
	_best_before = Progress.best_time(Game.selected_mission_id)

	_minimap = Minimap.new()
	_minimap.position = Vector2(1100, 16)
	_minimap.size = Vector2(164, 110)
	_minimap.local_hero = player
	root.add_child(_minimap)

	EventBus.match_ended.connect(_on_match_ended)
	EventBus.encounter_stage.connect(_on_stage)
	EventBus.encounter_hint.connect(_on_hint)
	EventBus.encounter_finished.connect(_on_encounter_finished)
	EventBus.item_equipped.connect(_on_item_equipped)
	# Сигнал может появиться позже; подключаемся только если он есть.
	if EventBus.has_signal("boss_engaged"):
		EventBus.connect("boss_engaged", _on_boss_engaged)


func _panel(parent: Control, pos: Vector2, size: Vector2, bg: Color) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = Color(0.42, 0.52, 0.62, 0.26)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)
	parent.add_child(panel)
	return panel


func _make_label(parent: Control, pos: Vector2, size: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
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
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.border_color = color.lightened(0.35)
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(5)
	fill.shadow_color = Color(color.r, color.g, color.b, 0.45)
	fill.shadow_size = 5
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.012, 0.020, 0.030, 0.92)
	bg.border_color = Color(0.38, 0.46, 0.54, 0.42)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(5)
	bg.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	bg.shadow_size = 2
	bar.add_theme_stylebox_override("background", bg)
	parent.add_child(bar)
	return bar


func _build_boss_bar(root: Control) -> void:
	_boss_root = Control.new()
	_boss_root.position = Vector2(0, 60)
	_boss_root.size = Vector2(1280, 60)
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.visible = false
	root.add_child(_boss_root)

	var panel := Panel.new()
	panel.position = Vector2(425, 0)
	panel.size = Vector2(430, 52)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.015, 0.018, 0.72)
	style.border_color = Color(0.68, 0.18, 0.20, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.shadow_color = Color(0.35, 0.02, 0.03, 0.30)
	style.shadow_size = 8
	panel.add_theme_stylebox_override("panel", style)
	_boss_root.add_child(panel)

	_boss_name = Label.new()
	_boss_name.text = "БОСС"
	_boss_name.position = Vector2(10, 4)
	_boss_name.size = Vector2(410, 18)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_name.add_theme_font_size_override("font_size", 13)
	_boss_name.add_theme_color_override("font_color", Color(1.0, 0.82, 0.55))
	_boss_name.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_boss_name.add_theme_constant_override("shadow_offset_x", 1)
	_boss_name.add_theme_constant_override("shadow_offset_y", 1)
	panel.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.position = Vector2(12, 27)
	_boss_bar.size = Vector2(406, 15)
	_boss_bar.show_percentage = false
	_boss_bar.max_value = 1.0
	_boss_bar.step = 0.001
	_boss_bar.value = 1.0
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.72, 0.14, 0.16)
	fill.border_color = Color(1.0, 0.45, 0.36)
	fill.set_border_width_all(1)
	fill.set_corner_radius_all(4)
	fill.shadow_color = Color(1.0, 0.20, 0.12, 0.40)
	fill.shadow_size = 6
	_boss_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.01, 0.012, 0.92)
	bg.border_color = Color(0.55, 0.20, 0.20, 0.6)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(4)
	_boss_bar.add_theme_stylebox_override("background", bg)
	panel.add_child(_boss_bar)


func _process(delta: float) -> void:
	_ui_time += delta

	if player != null and is_instance_valid(player):
		var hp_target := clampf(player.hp / maxf(player.max_hp, 1.0), 0.0, 1.0)
		var mana_target := clampf(player.mana / maxf(player.max_mana, 1.0), 0.0, 1.0)
		var k := clampf(delta * 10.0, 0.0, 1.0)
		_hp.value = lerpf(_hp.value, hp_target, k)
		_mana.value = lerpf(_mana.value, mana_target, k)
		_update_danger(delta, hp_target if player.alive else 1.0)
		_update_slot_fills()
	else:
		_update_danger(delta, 1.0)
	_update_boss(delta)

	_acc += delta
	if _acc < 0.1:
		return
	_acc = 0.0
	if _minimap != null:
		_minimap.visible = Settings.minimap
		if Settings.minimap:
			_minimap.local_hero = player
			_minimap.refresh()

	if _toast_time > 0.0:
		_toast_time -= 0.1
		if _toast_time <= 0.0:
			_toast.visible = false

	if player == null or not is_instance_valid(player):
		return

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


func _update_danger(delta: float, hp_target: float) -> void:
	var want := clampf((0.25 - hp_target) / 0.25, 0.0, 1.0)
	_danger_alpha = lerpf(_danger_alpha, want, clampf(delta * 4.0, 0.0, 1.0))
	if _danger_alpha <= 0.01:
		_danger.visible = false
		return
	_danger.visible = true
	var pulse := 0.62 + 0.22 * sin(_ui_time * 5.2)
	_danger.modulate.a = _danger_alpha * pulse


func _update_slot_fills() -> void:
	if player == null or not is_instance_valid(player):
		return
	for i in _slot_fills.size():
		var fill := _slot_fills[i]
		if i >= player.abilities.size():
			fill.visible = false
			if i < _slot_ready.size():
				_slot_ready[i].visible = false
			continue
		var ab := player.abilities[i]
		var ratio := 0.0
		if player.level < ab.def.unlock_level:
			ratio = 1.0
		elif ab.cooldown_left > 0.01:
			ratio = clampf(ab.cooldown_left / maxf(ab.def.cooldown, 0.01), 0.0, 1.0)
		fill.visible = ratio > 0.015
		fill.position.y = 1.0
		fill.size.y = 54.0 * ratio
		if i < _slot_ready.size():
			_slot_ready[i].visible = ratio <= 0.015 and player.level >= ab.def.unlock_level


func _update_boss(delta: float) -> void:
	_boss_scan -= delta
	if _boss_scan <= 0.0:
		_boss_scan = 0.5
		_find_boss()

	if _boss == null or not is_instance_valid(_boss) or not _boss.alive:
		_boss_root.visible = false
		_boss = null
		return

	_boss_root.visible = true
	_boss_name.text = _boss_title(_boss)
	var ratio := clampf(_boss.hp / maxf(_boss.max_hp, 1.0), 0.0, 1.0)
	_boss_bar.value = lerpf(_boss_bar.value, ratio, clampf(delta * 8.0, 0.0, 1.0))


func _find_boss() -> void:
	if _boss != null and is_instance_valid(_boss) and _boss.alive:
		return
	_boss = null
	for n in get_tree().get_nodes_in_group("units"):
		if n is Boss or n is Colossus:
			var u := n as Unit
			if u.alive:
				_boss = u
				_boss_bar.value = 1.0
				return


func _boss_title(unit: Unit) -> String:
	var custom = unit.get("display_name")
	if custom != null and str(custom) != "":
		return str(custom).to_upper()
	if unit is Colossus:
		return "КОЛОСС"
	if unit is Oracle:
		return "ОРАКУЛ"
	return "СТРАЖ РАЗЛОМА"


func _on_boss_engaged(_payload = null) -> void:
	# Сигнал может нести имя босса или узел — нам достаточно пересканировать группу.
	_boss_scan = 0.0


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
	_result.visible = false
	_show_summary(winner_team)
	_boss_root.visible = false
	_boss = null
	_danger.visible = false


## Итог миссии: заголовок, время, уровень, угли и лучшее время.
func _build_summary(root: Control) -> void:
	_summary = Control.new()
	_summary.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary.visible = false
	root.add_child(_summary)
	_summary.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.028, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_summary.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_summary_panel = PanelContainer.new()
	_summary_panel.custom_minimum_size = Vector2(470, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 0.97)
	style.border_color = Color(0.85, 0.7, 0.3, 0.6)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(10)
	style.set_content_margin_all(24)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 20
	_summary_panel.add_theme_stylebox_override("panel", style)
	center.add_child(_summary_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_summary_panel.add_child(box)

	_summary_title = Label.new()
	_summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title.add_theme_font_size_override("font_size", 44)
	box.add_child(_summary_title)

	_summary_sub = Label.new()
	_summary_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_sub.add_theme_font_size_override("font_size", 15)
	_summary_sub.add_theme_color_override("font_color", Color(0.7, 0.76, 0.82))
	box.add_child(_summary_sub)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	_summary_stats = Label.new()
	_summary_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_stats.add_theme_font_size_override("font_size", 15)
	_summary_stats.add_theme_color_override("font_color", Color(0.9, 0.94, 0.98))
	_summary_stats.add_theme_constant_override("line_spacing", 6)
	box.add_child(_summary_stats)

	_summary_hint = Label.new()
	_summary_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_hint.add_theme_font_size_override("font_size", 12)
	_summary_hint.add_theme_color_override("font_color", Color(0.55, 0.62, 0.7))
	box.add_child(_summary_hint)


func _show_summary(winner_team: int) -> void:
	if _summary == null:
		return
	var won := winner_team == 0
	_summary.visible = true
	_summary_title.text = "ПОБЕДА" if won else "ПОРАЖЕНИЕ"
	_summary_title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.35) if won else Color(0.9, 0.36, 0.32))
	_summary_sub.text = Catalog.mission_title(Game.selected_mission_id)

	var t := int(Game.match_time)
	var time_text := "%02d:%02d" % [int(t / 60.0), t % 60]
	var lines: Array[String] = ["Время: %s" % time_text]
	if player != null and is_instance_valid(player):
		lines.append("Уровень: %d" % player.level)
	if won:
		lines.append("Угли: +%d" % (2 + int((player.level if player != null else 1) / 3.0)))
	if won and _best_before <= 0.0:
		lines.append("Первая победа в миссии")
	elif won and float(t) < _best_before:
		lines.append("Новое лучшее время! (было %d с)" % int(_best_before))
	elif _best_before > 0.0:
		lines.append("Лучшее время: %d с" % int(_best_before))
	_summary_stats.text = "\n".join(lines)
	_summary_hint.text = "Enter — в лагерь · Esc — пауза" if Game.net_mode == "solo" else "Enter — выйти в меню"
	_summary.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_summary, "modulate:a", 1.0, 0.28)
