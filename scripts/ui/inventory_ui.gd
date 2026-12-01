class_name InventoryUI
extends CanvasLayer
## Полноэкранный инвентарь: экипировка, сумка, сундук, лавка, сравнение статов.

signal closed

const TAB_BAG := "bag"
const TAB_STASH := "stash"
const TAB_VENDOR := "vendor"
const SLOT_KEYS := ["weapon", "armor", "trinket"]
const SLOT_NAMES := {"weapon": "Оружие", "armor": "Броня", "trinket": "Аксессуар"}

var hero: Hero
var allow_stash := false
var allow_vendor := false
var start_tab := TAB_BAG
var _tab := TAB_BAG
var _selected_inst: Dictionary = {}
var _selected_source := ""

var _grid: GridContainer
var _detail_name: Label
var _detail_meta: Label
var _detail_stats: Label
var _detail_desc: Label
var _actions: HBoxContainer
var _status: Label
var _ember_label: Label
var _tab_buttons: Dictionary = {}
var _stats_label: Label
var _equip_buttons: Dictionary = {}
var _quick_buttons: Array[Button] = []


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	_tab = start_tab
	if _tab == TAB_STASH and not allow_stash:
		_tab = TAB_BAG
	if _tab == TAB_VENDOR and not allow_vendor:
		_tab = TAB_BAG

	var bg := ColorRect.new()
	bg.color = Color(0.010, 0.014, 0.018, 0.88)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	box.add_child(header)
	var title := Label.new()
	title.text = "ИНВЕНТАРЬ"
	title.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_label(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	_ember_label = Label.new()
	_ember_label.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_label(_ember_label, "gold")
	header.add_child(_ember_label)
	var close := _button("Закрыть", Vector2(96, 34), false)
	close.pressed.connect(_close)
	header.add_child(close)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(main)

	main.add_child(_build_left())
	main.add_child(_build_center())
	main.add_child(_build_right())

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_status, "muted")
	box.add_child(_status)

	_refresh_all()


func _build_left() -> Control:
	var panel := PanelContainer.new()
	UiStyle.apply_container(panel, "stone")
	panel.custom_minimum_size = Vector2(230, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var name := Label.new()
	name.text = Catalog.hero_by_id(Game.selected_hero_id).display_name if Catalog.hero_by_id(Game.selected_hero_id) != null else "Герой"
	name.add_theme_font_size_override("font_size", 22)
	UiStyle.apply_label(name, "gold")
	vb.add_child(name)

	_stats_label = Label.new()
	_stats_label.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_stats_label, "cool")
	vb.add_child(_stats_label)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)

	var eq_title := Label.new()
	eq_title.text = "ЭКИПИРОВКА"
	eq_title.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(eq_title, "muted")
	vb.add_child(eq_title)

	for key in SLOT_KEYS:
		var b := _button(SLOT_NAMES[key], Vector2(0, 46), false)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void: _unequip_slot(key))
		vb.add_child(b)
		_equip_buttons[key] = b

	var qtitle := Label.new()
	qtitle.text = "РАСХОДНИКИ  ·  1 / 2 / 3"
	qtitle.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(qtitle, "muted")
	vb.add_child(qtitle)
	var quick := HBoxContainer.new()
	quick.add_theme_constant_override("separation", 4)
	vb.add_child(quick)
	for i in 3:
		var b := _button(str(i + 1), Vector2(46, 46), false)
		b.pressed.connect(func() -> void:
			Inventory.use_consumable(i, hero)
			_refresh_all()
		)
		quick.add_child(b)
		_quick_buttons.append(b)

	var tip := Label.new()
	tip.text = "Двойной клик — надеть/использовать.\nI или Esc — закрыть."
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tip.add_theme_font_size_override("font_size", 11)
	UiStyle.apply_label(tip, "muted")
	vb.add_child(tip)
	return panel


func _build_center() -> Control:
	var panel := PanelContainer.new()
	UiStyle.apply_container(panel, "stone")
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vb.add_child(tabs)
	for spec in [[TAB_BAG, "Сумка"], [TAB_STASH, "Сундук"], [TAB_VENDOR, "Лавка"]]:
		var key := String(spec[0])
		if key == TAB_STASH and not allow_stash:
			continue
		if key == TAB_VENDOR and not allow_vendor:
			continue
		var b := _button(String(spec[1]), Vector2(88, 34), key == _tab)
		b.pressed.connect(func() -> void: _switch_tab(key))
		tabs.add_child(b)
		_tab_buttons[key] = b

	var sort := _button("Сортировать", Vector2(120, 34), false)
	sort.pressed.connect(func() -> void:
		Inventory.sort_bag()
		_refresh_all()
	)
	tabs.add_child(sort)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 6
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(_grid)
	return panel


func _build_right() -> Control:
	var panel := PanelContainer.new()
	UiStyle.apply_container(panel, "stone")
	panel.custom_minimum_size = Vector2(280, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	panel.add_child(vb)

	_detail_name = Label.new()
	_detail_name.add_theme_font_size_override("font_size", 20)
	_detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_detail_name, "gold")
	vb.add_child(_detail_name)

	_detail_meta = Label.new()
	_detail_meta.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_detail_meta, "cool")
	vb.add_child(_detail_meta)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	vb.add_child(rule)

	_detail_stats = Label.new()
	_detail_stats.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(_detail_stats, "body")
	vb.add_child(_detail_stats)

	_detail_desc = Label.new()
	_detail_desc.add_theme_font_size_override("font_size", 12)
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiStyle.apply_label(_detail_desc, "muted")
	vb.add_child(_detail_desc)

	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 5)
	vb.add_child(_actions)
	return panel


func _switch_tab(tab: String) -> void:
	_tab = tab
	_selected_inst = {}
	_selected_source = ""
	for key in _tab_buttons.keys():
		var b := _tab_buttons[key] as Button
		b.add_theme_stylebox_override("normal", UiStyle.button("normal", key == tab))
	_refresh_all()


func _refresh_all() -> void:
	_ember_label.text = "Угли: %d" % Progress.embers()
	_refresh_stats()
	_refresh_equipment()
	_refresh_grid()
	_refresh_details()


func _refresh_stats() -> void:
	if hero == null or not is_instance_valid(hero):
		_stats_label.text = "Герой не выбран"
		return
	var s := Inventory.stats_for(hero)
	_stats_label.text = "Урон ×%.2f   HP +%d\nКД ×%.2f   Лечение ×%.2f\nУровень %d" % [
		float(s["damage"]), int(s["hp"]), float(s["cooldown"]), float(s["heal"]), hero.level
	]


func _refresh_equipment() -> void:
	for key in SLOT_KEYS:
		var b := _equip_buttons[key] as Button
		var inst = Inventory.equipped().get(key)
		if inst == null or (inst as Dictionary).is_empty():
			b.text = "%s: пусто" % SLOT_NAMES[key]
			b.modulate = Color(1, 1, 1, 0.7)
		else:
			var def := Inventory.def_of(inst)
			b.text = "%s: %s" % [SLOT_NAMES[key], def.title if def != null else "?"]
			b.modulate = Inventory.rarity_color(int((inst as Dictionary).get("rarity", 0)))
	var slots := Inventory.consumables()
	for i in _quick_buttons.size():
		var b := _quick_buttons[i]
		var inst = slots[i] if i < slots.size() else null
		if inst == null or (inst as Dictionary).is_empty():
			b.text = "%d\n—" % (i + 1)
			b.modulate = Color(1, 1, 1, 0.55)
		else:
			var def := Inventory.def_of(inst)
			var qty := int((inst as Dictionary).get("qty", 1))
			b.text = "%d\n×%d" % [i + 1, qty]
			b.tooltip_text = def.title if def != null else ""
			b.modulate = Inventory.rarity_color(int((inst as Dictionary).get("rarity", 0)))


func _refresh_grid() -> void:
	for c in _grid.get_children():
		c.queue_free()
	if _tab == TAB_VENDOR:
		var stock := Inventory.vendor_stock()
		for i in stock.size():
			var inst: Dictionary = (stock[i] as Dictionary).duplicate(true)
			inst["vendor_index"] = i
			var def := Inventory.def_of(inst)
			if def != null:
				_grid.add_child(_make_item_button(def, inst, "vendor"))
		return
	var arr := Inventory.bag() if _tab == TAB_BAG else Inventory.stash()
	var limit := InventoryStore.BAG_SIZE if _tab == TAB_BAG else InventoryStore.STASH_SIZE
	for i in limit:
		if i < arr.size() and arr[i] != null:
			var inst: Dictionary = arr[i]
			var def := Inventory.def_of(inst)
			if def != null:
				_grid.add_child(_make_item_button(def, inst, _tab))
				continue
		_grid.add_child(_empty_slot())


func _empty_slot() -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(56, 56)
	p.add_theme_stylebox_override("panel", UiStyle.slot())
	p.modulate = Color(1, 1, 1, 0.35)
	return p


func _make_item_button(def: ItemDef, inst: Dictionary, source: String) -> Control:
	var b := Button.new()
	b.custom_minimum_size = Vector2(56, 56)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", UiStyle.slot_tint(Inventory.rarity_color(int(inst.get("rarity", def.rarity)))))
	b.tooltip_text = Inventory.display_title(inst)
	var icon := TextureRect.new()
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = Inventory.icon_for(inst)
	icon.position = Vector2(8, 6)
	icon.size = Vector2(44, 44)
	icon.modulate = Inventory.rarity_color(int(inst.get("rarity", def.rarity)))
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	var qty := int(inst.get("qty", 1))
	if qty > 1:
		var q := Label.new()
		q.text = str(qty)
		q.position = Vector2(0, 41)
		q.size = Vector2(55, 15)
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q.add_theme_font_size_override("font_size", 12)
		q.add_theme_color_override("font_color", Color(0.98, 0.92, 0.74))
		q.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(q)
	b.pressed.connect(func() -> void: _select_item(def, inst, source))
	b.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.double_click:
			_activate(def, inst, source)
	)
	return b


func _select_item(def: ItemDef, inst: Dictionary, source: String) -> void:
	_selected_inst = inst.duplicate()
	_selected_inst["id"] = def.id
	_selected_source = source
	_refresh_details()


func _refresh_details() -> void:
	for c in _actions.get_children():
		c.queue_free()
	var def := Inventory.def_of(_selected_inst) if not _selected_inst.is_empty() else null
	if def == null:
		_detail_name.text = "Выберите предмет"
		_detail_meta.text = ""
		_detail_stats.text = ""
		_detail_desc.text = "Клик по предмету — детали. Двойной клик — надеть или использовать."
		return
	_detail_name.text = def.title
	_detail_name.add_theme_color_override("font_color", Inventory.rarity_color(int(_selected_inst.get("rarity", def.rarity))))
	var rarity := int(_selected_inst.get("rarity", def.rarity))
	_detail_meta.text = "%s · %s%s" % [
		"Экипировка" if def.kind == ItemDef.Kind.GEAR else ("Расходник" if def.kind == ItemDef.Kind.CONSUMABLE else "Материал"),
		Catalog.rarity_name(rarity),
		(" · %d шт." % int(_selected_inst.get("qty", 1))) if int(_selected_inst.get("qty", 1)) > 1 else "",
	]
	_detail_stats.text = _inst_stats(def, _selected_inst)
	if _selected_source == "vendor":
		_detail_stats.text += "\n\nЦена: %d углей" % Inventory.price_of(_selected_inst)
	if def.kind == ItemDef.Kind.GEAR:
		_detail_stats.text += _compare_gear(_selected_inst)
	_detail_desc.text = def.description
	var uid := int(_selected_inst.get("uid", -1))
	if _selected_source == "bag":
		if def.kind == ItemDef.Kind.GEAR:
			_add_action("Надеть", func() -> void: _equip(uid))
		elif def.kind == ItemDef.Kind.CONSUMABLE:
			_add_action("Использовать", func() -> void: _use(uid))
			for i in 3:
				_add_action("В %d" % (i + 1), func() -> void: _assign_consumable(uid, i))
		if allow_stash or _tab == TAB_STASH:
			_add_action("В сундук", func() -> void: _deposit(uid))
		_add_action("Продать", func() -> void: _sell(uid))
	elif _selected_source == "stash":
		_add_action("Забрать", func() -> void: _withdraw(uid))
		_add_action("Продать", func() -> void: _sell(uid))
	elif _selected_source == "vendor":
		var index := int(_selected_inst.get("vendor_index", -1))
		_add_action("Купить · %d" % Inventory.price_of(_selected_inst), func() -> void: _buy_vendor(index))


func _add_action(text: String, cb: Callable) -> void:
	var b := _button(text, Vector2(0, 32), true)
	b.pressed.connect(func() -> void:
		cb.call()
		_refresh_all()
	)
	_actions.add_child(b)


func _compare_gear(inst: Dictionary) -> String:
	var def := Inventory.def_of(inst)
	if def == null:
		return ""
	var key: String = SLOT_KEYS[int(def.slot)]
	var cur = Inventory.equipped().get(key)
	if cur == null or (cur as Dictionary).is_empty():
		return "\n\nСейчас: пусто"
	var cur_def := Inventory.def_of(cur)
	if cur_def == null:
		return ""
	var a := Inventory.stats_of(inst)
	var b := Inventory.stats_of(cur)
	var dd := roundi((float(a["damage"]) - float(b["damage"])) * 100.0)
	var dh := roundi(float(a["hp"]) - float(b["hp"]))
	var dc := roundi((float(a["cooldown"]) - float(b["cooldown"])) * 100.0)
	return "\n\nНадето: %s\nУрон %+d%% · HP %+d · КД %+d%%" % [cur_def.title, dd, dh, dc]


func _inst_stats(def: ItemDef, inst: Dictionary) -> String:
	var lines: Array[String] = []
	if def.kind == ItemDef.Kind.CONSUMABLE:
		if def.heal_percent > 0.0:
			lines.append("Лечение: +%d%% HP" % int(def.heal_percent * 100.0))
		if def.mana_restore > 0.0:
			lines.append("Мана: +%d" % int(def.mana_restore))
		if def.area_damage > 0.0:
			lines.append("Урон по площади: %d (R %.1f)" % [int(def.area_damage), def.area_radius])
	else:
		var s := Inventory.stats_of(inst)
		if not is_equal_approx(float(s["damage"]), 1.0):
			lines.append("Урон: %+d%%" % roundi((float(s["damage"]) - 1.0) * 100.0))
		if float(s["hp"]) > 0.0:
			lines.append("HP: +%d" % roundi(float(s["hp"])))
		if not is_equal_approx(float(s["cooldown"]), 1.0):
			lines.append("КД: %+d%%" % roundi((float(s["cooldown"]) - 1.0) * 100.0))
		if not is_equal_approx(float(s["heal"]), 1.0):
			lines.append("Лечение: %+d%%" % roundi((float(s["heal"]) - 1.0) * 100.0))
		for affix in Inventory.affix_lines(inst):
			lines.append("◆ " + affix)
	return "\n".join(lines) if not lines.is_empty() else "Без бонусов"


func _activate(def: ItemDef, inst: Dictionary, source: String) -> void:
	var uid := int(inst.get("uid", -1))
	if source == "vendor":
		_buy_vendor(int(inst.get("vendor_index", -1)))
	elif source == "bag" and def.kind == ItemDef.Kind.GEAR:
		_equip(uid)
	elif source == "bag" and def.kind == ItemDef.Kind.CONSUMABLE:
		_use(uid)
	elif source == "stash":
		_withdraw(uid)
	_refresh_all()


func _equip(uid: int) -> void:
	if Inventory.equip(uid, hero):
		_status.text = "Предмет надет."
	else:
		_status.text = "Не удалось надеть: нет места или неверный слот."


func _unequip_slot(key: String) -> void:
	if Inventory.unequip(key, hero):
		_selected_inst = {}
		_status.text = "Предмет снят."
	_refresh_all()


func _use(uid: int) -> void:
	var idx := Inventory.find_bag(uid)
	if idx < 0:
		return
	var inst: Dictionary = Inventory.bag()[idx]
	var def := Inventory.def_of(inst)
	if def == null:
		return
	if def.kind == ItemDef.Kind.CONSUMABLE:
		for i in 3:
			var slot = Inventory.consumables()[i]
			if slot != null and int((slot as Dictionary).get("uid", -1)) == uid:
				Inventory.use_consumable(i, hero)
				_status.text = "Использовано: %s" % def.title
				return
		_status.text = "Сначала положите расходник в слот 1/2/3."
	else:
		_equip(uid)


func _assign_consumable(uid: int, slot: int) -> void:
	if Inventory.equip_consumable(uid, slot):
		_status.text = "Расходник в слоте %d." % (slot + 1)
	else:
		_status.text = "Не удалось положить в слот."


func _deposit(uid: int) -> void:
	_status.text = "В сундук." if Inventory.deposit(uid) else "Сундук полон."
func _withdraw(uid: int) -> void:
	_status.text = "Из сундука." if Inventory.withdraw(uid) else "В сумке нет места."
func _sell(uid: int) -> void:
	_status.text = "Продано." if Inventory.sell(uid) else "Не удалось продать."
func _buy(def_id: String) -> void:
	_status.text = "Куплено." if Inventory.buy(def_id) else "Не хватает углей или места."
func _buy_vendor(index: int) -> void:
	_status.text = "Куплено." if Inventory.buy_vendor(index) else "Не хватает углей или места."


func _button(text: String, min_size: Vector2, primary: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	UiStyle.apply_button(b, primary)
	return b


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_I:
			_close()
			get_viewport().set_input_as_handled()
