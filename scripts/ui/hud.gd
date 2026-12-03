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
var _mission: Label
var _interact: Label
var _level: Label
var _skill: Label
var _xp: ProgressBar
var _hero_name: Label
var _portrait: TextureRect
var _slots: Array[Label] = []
var _slot_names: Array[Label] = []
var _slot_fills: Array[ColorRect] = []
var _slot_panels: Array[Panel] = []
var _ability_tip: PanelContainer
var _tip_title: Label
var _tip_body: Label
var _consumable_panels: Array[Panel] = []
var _consumable_icons: Array[TextureRect] = []
var _consumable_counts: Array[Label] = []
var _quest_panel: Panel
var _quest_title: Label
var _quest_body: Label
var _slot_ready: Array[ColorRect] = []
var _result: Label
var _toast: Label
var _modifier: Label
var _artifact_label: Label
var _rescue_label: Label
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
var _minimap_frame: Panel
var _ui_time := 0.0

var _danger: TextureRect
var _danger_alpha := 0.0
var _boss_root: Control
var _boss_name: Label
var _boss_bar: ProgressBar
var _boss: Unit
var _boss_scan := 0.0
var _model: HudModel
var _overtips: Overtips


func _ready() -> void:
	layer = 10
	add_to_group("hud")

	# Модель и овертипы создаются раньше HUD-root: бары рисуются под панелями.
	_model = HudModel.new()
	_model.name = "HudModel"
	add_child(_model)
	if Overtips.is_enabled():
		_overtips = Overtips.new()
		_overtips.name = "Overtips"
		_overtips.model = _model
		_overtips.player = player
		add_child(_overtips)
		_overtips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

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

	# Панели A+B: графитовая база, золото, крупные карточки.
	_panel(root, Vector2(18, 14), Vector2(372, 150), Color(0.015, 0.025, 0.038, 0.52), "card")
	_panel(root, Vector2(402, 14), Vector2(476, 64), Color(0.015, 0.025, 0.038, 0.58), "card")
	_panel(root, Vector2(966, 14), Vector2(296, 100), Color(0.015, 0.025, 0.038, 0.58), "card")

	var portrait_frame := Panel.new()
	portrait_frame.position = Vector2(30, 30)
	portrait_frame.size = Vector2(92, 112)
	portrait_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_frame.add_theme_stylebox_override("panel", UiStyle.slot_tint(UiStyle.GOLD))
	root.add_child(portrait_frame)

	_portrait = TextureRect.new()
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hero_id := Game.selected_hero_id
	if player != null and player.hero_def != null:
		hero_id = String(player.hero_def.id)
	var portrait_path := "res://assets/ui/portraits/%s.svg" % hero_id
	if ResourceLoader.exists(portrait_path):
		_portrait.texture = load(portrait_path)
	portrait_frame.add_child(_portrait)
	_portrait.position = Vector2(8, 8)
	_portrait.size = Vector2(76, 96)

	_hero_name = _make_label(root, Vector2(136, 22), Vector2(236, 28), 22)
	UiStyle.apply_label(_hero_name, "gold")
	_hero_name.text = "ГЕРОЙ"

	_objective = _make_label(root, Vector2(416, 35), Vector2(340, 28), 17)
	UiStyle.apply_label(_objective, "gold")
	_objective.text = ""

	_mission = _make_label(root, Vector2(416, 18), Vector2(340, 18), 11)
	UiStyle.apply_label(_mission, "muted")
	_mission.text = Catalog.mission_title(Game.selected_mission_id).to_upper()

	_hint = _make_label(root, Vector2(404, 84), Vector2(470, 34), 13)
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_hint, "cool")
	_hint.text = ""

	_modifier = _make_label(root, Vector2(404, 120), Vector2(470, 18), 12)
	UiStyle.apply_label(_modifier, "gold")
	_modifier.visible = false

	_artifact_label = _make_label(root, Vector2(976, 120), Vector2(276, 18), 12)
	UiStyle.apply_label(_artifact_label, "gold")
	_artifact_label.visible = Game.selected_mission_id in ["catacombs", "sunken_cave", "ash_village"]
	_artifact_label.text = "%s 0/100" % _charge_word()
	EventBus.artifact_charge.connect(_on_artifact_charge)

	_rescue_label = _make_label(root, Vector2(976, 140), Vector2(276, 18), 12)
	UiStyle.apply_label(_rescue_label, "gold")
	_rescue_label.visible = false

	_level = _make_label(root, Vector2(136, 48), Vector2(230, 18), 12)
	UiStyle.apply_label(_level, "cool")
	_skill = _make_label(root, Vector2(300, 48), Vector2(78, 18), 11)
	UiStyle.apply_label(_skill, "gold")

	_hp_text = _make_label(root, Vector2(136, 66), Vector2(230, 18), 13)
	UiStyle.apply_label(_hp_text, "body")
	_hp = _make_bar(root, Vector2(136, 84), Vector2(226, 15), UiStyle.HP)
	_mana_text = _make_label(root, Vector2(136, 102), Vector2(230, 16), 12)
	UiStyle.apply_label(_mana_text, "cyan")
	_mana = _make_bar(root, Vector2(136, 120), Vector2(226, 11), UiStyle.MANA)
	_xp = _make_bar(root, Vector2(136, 134), Vector2(226, 5), UiStyle.XP)

	_time = _make_label(root, Vector2(772, 16), Vector2(94, 32), 24)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiStyle.apply_label(_time, "title")
	_time.text = "00:00"
	var time_caption := _make_label(root, Vector2(772, 48), Vector2(94, 12), 9)
	time_caption.text = "ВРЕМЯ"
	time_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UiStyle.apply_label(time_caption, "muted")

	var keys := ["Q", "W", "E", "R"]
	for i in 4:
		var panel := Panel.new()
		panel.position = Vector2(420 + i * 110, 584)
		panel.size = Vector2(100, 120)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var able_color := Color(0.55, 0.7, 0.9)
		if player != null and i < player.abilities.size():
			able_color = player.abilities[i].def.color
		panel.add_theme_stylebox_override("panel", UiStyle.slot_tint(able_color))
		root.add_child(panel)
		_slot_panels.append(panel)

		var strip := ColorRect.new()
		strip.color = Color(able_color.r, able_color.g, able_color.b, 0.95)
		strip.position = Vector2(0, 0)
		strip.size = Vector2(100, 3)
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(strip)

		# Вертикальная заливка кулдауна: растёт сверху вниз.
		var fill := ColorRect.new()
		fill.color = Color(0.01, 0.015, 0.025, 0.72)
		fill.position = Vector2(3, 3)
		fill.size = Vector2(94, 0)
		fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fill.visible = false
		panel.add_child(fill)
		_slot_fills.append(fill)

		var key_label := Label.new()
		key_label.text = keys[i]
		key_label.position = Vector2(8, 6)
		key_label.size = Vector2(16, 16)
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_label.add_theme_font_size_override("font_size", 13)
		key_label.add_theme_color_override("font_color", UiStyle.GOLD_BRIGHT)
		key_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		key_label.add_theme_constant_override("shadow_offset_x", 1)
		key_label.add_theme_constant_override("shadow_offset_y", 1)
		panel.add_child(key_label)

		var icon := TextureRect.new()
		if player != null and i < player.abilities.size():
			var ability := player.abilities[i]
			var icon_hero := Game.selected_hero_id
			if player.hero_def != null:
				icon_hero = String(player.hero_def.id)
			icon.texture = AbilityIcons.for_ability(icon_hero, i, ability.def.cast_type)
			icon.modulate = ability.def.color
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.visible = icon.texture != null
		icon.z_index = 5
		panel.add_child(icon)
		icon.position = Vector2(18, 24)
		icon.size = Vector2(64, 52)
		icon.custom_minimum_size = Vector2(64, 52)

		var symbol := Label.new()
		symbol.text = _glyph(i)
		symbol.position = Vector2(18, 26)
		symbol.size = Vector2(64, 48)
		symbol.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		symbol.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
		symbol.add_theme_font_size_override("font_size", 26)
		UiStyle.apply_label(symbol, "body")
		symbol.add_theme_color_override("font_color", able_color)
		symbol.visible = icon.texture == null
		panel.add_child(symbol)

		var name_label := Label.new()
		name_label.position = Vector2(4, 81)
		name_label.size = Vector2(92, 13)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.clip_text = true
		name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_label.add_theme_font_size_override("font_size", 10)
		if player != null and i < player.abilities.size():
			name_label.text = player.abilities[i].def.display_name
		UiStyle.apply_label(name_label, "body")
		panel.add_child(name_label)
		_slot_names.append(name_label)

		var cd_label := Label.new()
		cd_label.position = Vector2(0, 96)
		cd_label.size = Vector2(100, 18)
		cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd_label.add_theme_font_size_override("font_size", 12)
		cd_label.add_theme_color_override("font_color", UiStyle.WARM_WHITE)
		cd_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		cd_label.add_theme_constant_override("shadow_offset_x", 1)
		cd_label.add_theme_constant_override("shadow_offset_y", 1)
		panel.add_child(cd_label)
		_slots.append(cd_label)

		var ready_line := ColorRect.new()
		ready_line.color = Color(able_color.r, able_color.g, able_color.b, 0.95)
		ready_line.position = Vector2(4, 116)
		ready_line.size = Vector2(92, 2)
		ready_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ready_line.visible = false
		panel.add_child(ready_line)
		_slot_ready.append(ready_line)

	_build_ability_tooltip(root)
	_build_consumables(root)
	_build_quest_tracker(root)
	_build_boss_bar(root)

	_result = _make_label(root, Vector2.ZERO, Vector2.ZERO, 48)
	_result.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_result.visible = false

	_toast = _make_label(root, Vector2(340, 152), Vector2(600, 26), 16)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.apply_label(_toast, "gold")
	_toast.visible = false

	_interact = _make_label(root, Vector2(340, 536), Vector2(600, 28), 17)
	_interact.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.apply_label(_interact, "gold")
	_interact.visible = false

	_build_summary(root)
	_best_before = Progress.best_time(Game.selected_mission_id)

	_minimap_frame = Panel.new()
	_minimap_frame.position = Vector2(1088, 558)
	_minimap_frame.size = Vector2(172, 122)
	_minimap_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply_panel(_minimap_frame, "minimap")
	root.add_child(_minimap_frame)

	_minimap = Minimap.new()
	_minimap.position = Vector2(1092, 564)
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


func _panel(parent: Control, pos: Vector2, size: Vector2, _bg: Color, kind := "plaque") -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply_panel(panel, kind)
	parent.add_child(panel)
	return panel


func _make_label(parent: Control, pos: Vector2, size: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	UiStyle.apply_label(l, "body")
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
	UiStyle.apply_bar(bar, color)
	parent.add_child(bar)
	return bar


func _build_ability_tooltip(root: Control) -> void:
	_ability_tip = PanelContainer.new()
	UiStyle.apply_container(_ability_tip, "card")
	_ability_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_tip.visible = false
	root.add_child(_ability_tip)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 3)
	_ability_tip.add_child(vb)
	_tip_title = Label.new()
	_tip_title.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_label(_tip_title, "gold")
	vb.add_child(_tip_title)
	_tip_body = Label.new()
	_tip_body.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_tip_body, "cool")
	vb.add_child(_tip_body)


func _update_ability_tooltip() -> void:
	if _ability_tip == null or player == null or not is_instance_valid(player):
		return
	var mouse := get_viewport().get_mouse_position()
	var index := -1
	for i in _slot_panels.size():
		if _slot_panels[i].get_global_rect().has_point(mouse):
			index = i
			break
	if index < 0 or index >= player.abilities.size():
		_ability_tip.visible = false
		return
	var ab := player.abilities[index]
	var d := ab.def
	_tip_title.text = "%s  [%s]" % [d.display_name, ["Q", "W", "E", "R"][index]]
	_tip_body.text = "КД %.1f с · мана %d\n%s" % [d.cooldown, int(d.mana_cost), _ability_hint(d)]
	_ability_tip.visible = true
	_ability_tip.reset_size()
	var vp := get_viewport().get_visible_rect().size
	var w := _ability_tip.size.x
	var h := _ability_tip.size.y
	var panel := _slot_panels[index]
	var pos := Vector2(panel.global_position.x + 28.0 - w * 0.5, panel.global_position.y - h - 10.0)
	pos.x = clampf(pos.x, 8.0, maxf(8.0, vp.x - w - 8.0))
	pos.y = maxf(8.0, pos.y)
	_ability_tip.global_position = pos


func _ability_hint(d: AbilityDef) -> String:
	var parts: Array[String] = []
	match d.behavior:
		AbilityDef.Behavior.ZONE, AbilityDef.Behavior.PLACE:
			parts.append("зона")
		AbilityDef.Behavior.LINE:
			parts.append("линия")
		AbilityDef.Behavior.CONE:
			parts.append("конус")
		AbilityDef.Behavior.LEAP:
			parts.append("рывок")
		AbilityDef.Behavior.SHIELD:
			parts.append("щит")
		AbilityDef.Behavior.HEAL:
			parts.append("лечение")
		AbilityDef.Behavior.PARRY:
			parts.append("парирование")
		AbilityDef.Behavior.DECOY, AbilityDef.Behavior.SUMMON:
			parts.append("приманка")
		AbilityDef.Behavior.CLEANSE:
			parts.append("очищение")
		AbilityDef.Behavior.TAUNT:
			parts.append("провокация")
		AbilityDef.Behavior.MARK:
			parts.append("метка")
		AbilityDef.Behavior.CHAIN:
			parts.append("цепь")
		AbilityDef.Behavior.BOOMERANG:
			parts.append("бумеранг")
		AbilityDef.Behavior.PUSH:
			parts.append("толчок")
		AbilityDef.Behavior.EXECUTE:
			parts.append("добивание")
		_:
			match d.cast_type:
				AbilityDef.CastType.PROJECTILE:
					parts.append("снаряд")
				AbilityDef.CastType.GROUND_AOE:
					parts.append("по площади")
				AbilityDef.CastType.SELF:
					parts.append("на себя")
				AbilityDef.CastType.TEAM_HEAL:
					parts.append("групповое лечение")
				_:
					parts.append("способность")
	if d.damage > 0.0:
		parts.append("урон %d" % int(d.damage))
	if d.heal > 0.0:
		parts.append("лечение %d" % int(d.heal))
	if d.shield > 0.0:
		parts.append("щит %d" % int(d.shield))
	if d.radius > 0.5:
		parts.append("радиус %.1f" % d.radius)
	return " · ".join(parts)


func _build_consumables(root: Control) -> void:
	for i in InventoryStore.CONSUMABLE_SLOTS:
		var panel := Panel.new()
		panel.position = Vector2(22 + i * 54, 648)
		panel.size = Vector2(48, 48)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", UiStyle.slot())
		root.add_child(panel)
		_consumable_panels.append(panel)
		var icon := TextureRect.new()
		icon.position = Vector2(6, 6)
		icon.size = Vector2(36, 36)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(icon)
		_consumable_icons.append(icon)
		var key := Label.new()
		key.text = str(i + 1)
		key.position = Vector2(3, 1)
		key.add_theme_font_size_override("font_size", 11)
		UiStyle.apply_label(key, "muted")
		panel.add_child(key)
		var count := Label.new()
		count.position = Vector2(0, 32)
		count.size = Vector2(46, 16)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.add_theme_font_size_override("font_size", 12)
		count.add_theme_color_override("font_color", Color(0.96, 0.90, 0.72))
		count.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		count.add_theme_constant_override("shadow_offset_x", 1)
		count.add_theme_constant_override("shadow_offset_y", 1)
		panel.add_child(count)
		_consumable_counts.append(count)
	Inventory.changed.connect(_refresh_consumables)
	_refresh_consumables()


func _refresh_consumables() -> void:
	var slots := Inventory.consumables()
	for i in _consumable_icons.size():
		var inst = slots[i] if i < slots.size() else null
		var icon := _consumable_icons[i]
		var count := _consumable_counts[i]
		if inst == null or (inst as Dictionary).is_empty():
			icon.texture = null
			count.text = ""
			_consumable_panels[i].modulate = Color(1, 1, 1, 0.45)
			continue
		var def := Inventory.def_of(inst)
		icon.texture = Inventory.icon_for(inst)
		_consumable_panels[i].modulate = Color.WHITE
		if def != null:
			icon.modulate = Inventory.rarity_color(int(inst.get("rarity", 0)))
		var qty := int((inst as Dictionary).get("qty", 1))
		count.text = str(qty) if qty > 1 else ""


func _build_quest_tracker(root: Control) -> void:
	_quest_panel = Panel.new()
	_quest_panel.position = Vector2(966, 14)
	_quest_panel.size = Vector2(296, 100)
	_quest_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply_panel(_quest_panel, "card")
	root.add_child(_quest_panel)
	_quest_title = _make_label(_quest_panel, Vector2(12, 8), Vector2(272, 20), 14)
	UiStyle.apply_label(_quest_title, "gold")
	_quest_body = _make_label(_quest_panel, Vector2(12, 30), Vector2(272, 60), 12)
	UiStyle.apply_label(_quest_body, "cool")
	_quest_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Quests.changed.connect(_refresh_quest_tracker)
	_refresh_quest_tracker()


func _refresh_quest_tracker() -> void:
	if _quest_panel == null:
		return
	var def := Quests.tracked_def()
	if def == null:
		_quest_panel.visible = false
		return
	_quest_panel.visible = true
	_quest_title.text = def.title
	var text := Quests.progress_text(def.id)
	if Quests.status(def.id) == "completed" and not Quests.claimed(def.id):
		text += "\nJ — забрать награду"
	_quest_body.text = text


func _build_boss_bar(root: Control) -> void:
	_boss_root = Control.new()
	_boss_root.position = Vector2(0, 86)
	_boss_root.size = Vector2(1280, 60)
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.visible = false
	root.add_child(_boss_root)

	var panel := Panel.new()
	panel.position = Vector2(360, 0)
	panel.size = Vector2(560, 50)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply_panel(panel, "plaque_boss")
	_boss_root.add_child(panel)

	_boss_name = Label.new()
	_boss_name.text = "БОСС"
	_boss_name.position = Vector2(10, 5)
	_boss_name.size = Vector2(540, 18)
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_name.add_theme_font_size_override("font_size", 14)
	UiStyle.apply_label(_boss_name, "gold")
	panel.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.position = Vector2(12, 26)
	_boss_bar.size = Vector2(536, 15)
	_boss_bar.show_percentage = false
	_boss_bar.max_value = 1.0
	_boss_bar.step = 0.001
	_boss_bar.value = 1.0
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiStyle.apply_bar(_boss_bar, UiStyle.BOSS)
	panel.add_child(_boss_bar)


func _process(delta: float) -> void:
	_ui_time += delta

	var snap := _player_snapshot()
	if not snap.is_empty():
		var hp_target := clampf(float(snap.get("hp", 0.0)) / maxf(float(snap.get("max_hp", 1.0)), 1.0), 0.0, 1.0)
		var mana_target := clampf(float(snap.get("mana", 0.0)) / maxf(float(snap.get("max_mana", 1.0)), 1.0), 0.0, 1.0)
		var k := clampf(delta * 10.0, 0.0, 1.0)
		_hp.value = lerpf(_hp.value, hp_target, k)
		_mana.value = lerpf(_mana.value, mana_target, k)
		_update_danger(delta, hp_target if bool(snap.get("alive", true)) else 1.0)
		_update_slot_fills()
		_update_ability_tooltip()
	else:
		_update_danger(delta, 1.0)
	_update_boss(delta)

	_acc += delta
	if _acc < 0.1:
		return
	_acc = 0.0
	if _minimap != null:
		_minimap.visible = Settings.minimap
		if _minimap_frame != null:
			_minimap_frame.visible = Settings.minimap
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
	snap = _player_snapshot()
	_hero_name.text = hero_name.to_upper()
	_hp_text.text = "HP   %d / %d" % [int(float(snap.get("hp", player.hp))), int(float(snap.get("max_hp", player.max_hp)))]
	_mana_text.text = "МАНА   %d / %d" % [int(float(snap.get("mana", player.mana))), int(float(snap.get("max_mana", player.max_mana)))]
	_level.text = "ур. %d · XP %d / %d" % [player.level, int(player.xp), int(player.xp_to_next)]
	if player.hero_def != null and player.hero_def.id == &"atlas":
		_skill.text = "Таланты: %d/3 (T)" % player.talent_picks.size()
		_skill.add_theme_color_override("font_color", UiStyle.CYAN)
	else:
		_skill.text = "Очки: %d" % player.skill_points
		_skill.add_theme_color_override("font_color", UiStyle.GOLD if player.skill_points > 0 else UiStyle.MUTED)
	_xp.value = maxf(player.xp / maxf(player.xp_to_next, 1.0), 0.02)

	var t := int(Game.match_time)
	_time.text = "%02d:%02d" % [int(t / 60.0), t % 60]

	for i in _slots.size():
		if i < player.abilities.size():
			var ab := player.abilities[i]
			if player.level < ab.def.unlock_level:
				_slots[i].text = "L%d" % ab.def.unlock_level
			elif player.queued_index == i:
				_slots[i].text = "…"
			elif ab.cooldown_left > 0.05:
				_slots[i].text = "%.1f" % ab.cooldown_left
			else:
				_slots[i].text = ""


## HUD читает HP/ману/щит из HudModel, а не дергает юнита каждый кадр.
func _player_snapshot() -> Dictionary:
	if player == null or not is_instance_valid(player):
		return {}
	if _model != null:
		var info := _model.info(player.net_id)
		if not info.is_empty():
			return info
	return {
		"hp": player.hp,
		"max_hp": player.max_hp,
		"mana": player.mana,
		"max_mana": player.max_mana,
		"alive": player.alive,
	}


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
		fill.position.y = 3.0
		fill.size.y = 114.0 * ratio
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
	var info := _model.info(_boss.net_id) if _model != null else {}
	var hp := float(info.get("hp", _boss.hp))
	var max_hp := float(info.get("max_hp", _boss.max_hp))
	var ratio := clampf(hp / maxf(max_hp, 1.0), 0.0, 1.0)
	_boss_bar.value = lerpf(_boss_bar.value, ratio, clampf(delta * 8.0, 0.0, 1.0))


func _find_boss() -> void:
	if _boss != null and is_instance_valid(_boss) and _boss.alive:
		return
	_boss = null
	if _model == null:
		return
	_model.scan_now()
	for id in _model.units:
		var info: Dictionary = _model.units[id]
		if not bool(info.get("alive", false)) or not bool(info.get("is_boss", false)):
			continue
		var u := _model.unit_ref(id)
		if u != null:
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


func _on_artifact_charge(value: int, target: int, label: String) -> void:
	if _artifact_label == null:
		return
	_artifact_label.visible = Game.selected_mission_id in ["catacombs", "sunken_cave", "ash_village"]
	if value >= target:
		_artifact_label.text = "%s заряжен — тайник открыт" % label
	else:
		_artifact_label.text = "%s %d/%d" % [label, value, target]


func _charge_word() -> String:
	match Game.selected_mission_id:
		"sunken_cave":
			return "Души"
		"ash_village":
			return "Пепел"
		_:
			return "Артефакт"


## Спасение жителей в деревне: постоянная строка, обновляется RescueQuest.
func set_rescue(text: String, visible_now := true) -> void:
	if _rescue_label == null:
		return
	_rescue_label.text = text
	_rescue_label.visible = visible_now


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


## Подсказка взаимодействия (сундук/NPC). Пустая строка — скрыть.
func set_interact_hint(text: String) -> void:
	if _interact == null:
		return
	_interact.text = text
	_interact.visible = text != ""


## Короткий тост в верхней части HUD (лут, сундук, подсказки).
func toast(text: String, seconds := 3.0) -> void:
	if _toast == null:
		return
	if text == "":
		_toast.visible = false
		_toast_time = 0.0
		return
	_toast.text = text
	_toast.visible = true
	_toast_time = maxf(seconds, 0.5)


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
	UiStyle.apply_container(_summary_panel, "summary")
	center.add_child(_summary_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_summary_panel.add_child(box)

	_summary_title = Label.new()
	_summary_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_title.add_theme_font_size_override("font_size", 44)
	UiStyle.apply_label(_summary_title, "gold")
	box.add_child(_summary_title)

	_summary_sub = Label.new()
	_summary_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_sub.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_label(_summary_sub, "cool")
	box.add_child(_summary_sub)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.28)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	_summary_stats = Label.new()
	_summary_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_stats.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_label(_summary_stats, "body")
	_summary_stats.add_theme_constant_override("line_spacing", 6)
	box.add_child(_summary_stats)

	_summary_hint = Label.new()
	_summary_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_summary_hint.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_summary_hint, "muted")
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
		lines.append("Угли: +%d" % Catalog.mission_ember_reward(Game.selected_mission_id, player.level if player != null else 1))
	if won and _best_before <= 0.0:
		lines.append("Первая победа в миссии")
	elif won and float(t) < _best_before:
		lines.append("Новое лучшее время! (было %d с)" % int(_best_before))
	elif _best_before > 0.0:
		lines.append("Лучшее время: %d с" % int(_best_before))
	_summary_stats.text = "\n".join(lines)
	if Game.net_mode != "solo":
		_summary_hint.text = "Enter — выйти в меню"
	elif Game.after_tutorial:
		_summary_hint.text = "Обучение пройдено · Enter — в лагерь"
	else:
		_summary_hint.text = "Enter — в лагерь · Esc — пауза"
	_summary.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_summary, "modulate:a", 1.0, 0.28)
