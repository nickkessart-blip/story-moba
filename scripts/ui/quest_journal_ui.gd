class_name QuestJournalUI
extends CanvasLayer
## Журнал квестов: активные / доступные / завершённые, детали и награды.

signal closed

var _tab := "active"
var _selected := ""
var _list: VBoxContainer
var _title: Label
var _summary: Label
var _progress: Label
var _reward: Label
var _actions: HBoxContainer
var _tab_buttons: Dictionary = {}


func _ready() -> void:
	layer = 46
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color(0.010, 0.014, 0.018, 0.90)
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
	box.add_child(header)
	var title := Label.new()
	title.text = "ЖУРНАЛ КВЕСТОВ"
	title.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_label(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close := _button("Закрыть", Vector2(96, 34), false)
	close.pressed.connect(_close)
	header.add_child(close)

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 12)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(main)

	var left := PanelContainer.new()
	UiStyle.apply_container(left, "stone")
	left.custom_minimum_size = Vector2(430, 0)
	main.add_child(left)
	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 8)
	left.add_child(lv)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	lv.add_child(tabs)
	for spec in [["active", "Активные"], ["available", "Доступные"], ["completed", "Завершённые"]]:
		var key := String(spec[0])
		var b := _button(String(spec[1]), Vector2(126, 34), key == _tab)
		b.pressed.connect(func() -> void: _switch_tab(key))
		tabs.add_child(b)
		_tab_buttons[key] = b
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	lv.add_child(scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 4)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_list)

	var right := PanelContainer.new()
	UiStyle.apply_container(right, "stone")
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right.add_child(rv)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_title, "gold")
	rv.add_child(_title)
	_summary = Label.new()
	_summary.add_theme_font_size_override("font_size", 13)
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiStyle.apply_label(_summary, "body")
	rv.add_child(_summary)
	_progress = Label.new()
	_progress.add_theme_font_size_override("font_size", 14)
	UiStyle.apply_label(_progress, "cool")
	rv.add_child(_progress)
	_reward = Label.new()
	_reward.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(_reward, "gold")
	rv.add_child(_reward)
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 6)
	rv.add_child(_actions)

	_refresh()


func _switch_tab(tab: String) -> void:
	_tab = tab
	_selected = ""
	for key in _tab_buttons.keys():
		(_tab_buttons[key] as Button).add_theme_stylebox_override("normal", UiStyle.button("normal", key == tab))
	_refresh()


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var defs := Quests.state_list(_tab)
	for def in defs:
		var b := _button(def.title, Vector2(0, 42), def.id == _selected)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(func() -> void:
			_selected = def.id
			_refresh()
		)
		_list.add_child(b)
	if _selected == "" and not defs.is_empty():
		var tracked := Quests.tracked_id()
		var found := false
		for d in defs:
			if d.id == tracked:
				_selected = d.id
				found = true
				break
		if not found:
			_selected = defs[0].id
	_show_selected()


func _show_selected() -> void:
	for c in _actions.get_children():
		c.queue_free()
	var def := QuestDB.by_id(_selected)
	if def == null:
		_title.text = "Выберите квест"
		_summary.text = ""
		_progress.text = ""
		_reward.text = ""
		return
	_title.text = def.title
	_summary.text = def.summary
	_progress.text = Quests.progress_text(def.id)
	_reward.text = "Награда: %d углей%s" % [
		def.reward_embers,
		(" · " + (Catalog.item_by_id(def.reward_item).title if Catalog.item_by_id(def.reward_item) != null else def.reward_item)) if def.reward_item != "" else "",
	]
	var st := Quests.status(def.id)
	if st == "available":
		_action("Принять", func() -> void: Quests.accept(def.id))
	elif st == "active":
		_action("Отслеживать", func() -> void: Quests.track(def.id))
	elif st == "completed" and not Quests.claimed(def.id):
		_action("Забрать награду", func() -> void: Quests.claim(def.id))
	else:
		var done := Label.new()
		done.text = "Награда получена"
		UiStyle.apply_label(done, "muted")
		_actions.add_child(done)


func _action(text: String, cb: Callable) -> void:
	var b := _button(text, Vector2(0, 36), true)
	b.pressed.connect(func() -> void:
		cb.call()
		_refresh()
	)
	_actions.add_child(b)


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
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_J:
			_close()
			get_viewport().set_input_as_handled()
