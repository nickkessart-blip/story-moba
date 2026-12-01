class_name MissionSelectUI
extends CanvasLayer
## Интерактивная карта миссий в духе Wayfinder: континент, дороги, узлы,
## панель деталей и запуск по клику. API прежний: closed / launch_on_select.

signal closed

var launch_on_select := false
var preserve_continue := false

const KEYART := "res://assets/ui/menu_keyart.jpg"

var _map: MissionMapCanvas
var _counter: Label
var _details: VBoxContainer
var _detail_icon: TextureRect
var _detail_title: Label
var _detail_tags: Label
var _detail_desc: Label
var _detail_reward: Label
var _detail_quest: Label
var _detail_best: Label
var _start: Button
var _focused := ""


func _ready() -> void:
	layer = 40
	process_mode = Node.PROCESS_MODE_ALWAYS

	_background()

	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 22)
	root.add_theme_constant_override("margin_right", 22)
	root.add_theme_constant_override("margin_top", 18)
	root.add_theme_constant_override("margin_bottom", 16)
	add_child(root)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	root.add_child(box)

	box.add_child(_build_header())

	var main := HBoxContainer.new()
	main.add_theme_constant_override("separation", 14)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(main)

	var map_panel := PanelContainer.new()
	UiStyle.apply_container(map_panel, "stone")
	map_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_child(map_panel)

	_map = MissionMapCanvas.new()
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map.node_chosen.connect(_on_node_chosen)
	_map.node_focused.connect(_on_node_focused)
	map_panel.add_child(_map)

	var detail_panel := PanelContainer.new()
	UiStyle.apply_container(detail_panel, "stone")
	detail_panel.custom_minimum_size = Vector2(326, 0)
	main.add_child(detail_panel)
	_build_details(detail_panel)

	var hint := Label.new()
	hint.text = "Клик по узлу — выбрать · повторный клик или «Начать» — в бой · ←/→ — узлы · Esc — назад"
	hint.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(hint, "muted")
	box.add_child(hint)

	_focused = Game.selected_mission_id
	if _focused == "" or not Catalog.mission_list().has(_focused):
		_focused = Catalog.mission_list()[0]
	_map.build(_focused)
	_show_details(_focused)
	_map.call_deferred("_place")


func _background() -> void:
	if ResourceLoader.exists(KEYART):
		var art := TextureRect.new()
		art.texture = load(KEYART)
		art.material = UiStyle.paint_material()
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.modulate = Color(0.42, 0.48, 0.60)
		add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.010, 0.014, 0.020, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _build_header() -> Control:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)

	var title := Label.new()
	title.text = "КАРТА МИССИЙ"
	title.add_theme_font_size_override("font_size", 30)
	UiStyle.apply_label(title, "gold")
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)

	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 14)
	UiStyle.apply_label(_counter, "muted")
	_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_counter)

	var close := Button.new()
	close.text = "Назад"
	close.custom_minimum_size = Vector2(96, 34)
	close.add_theme_font_size_override("font_size", 15)
	UiStyle.apply_button(close)
	close.pressed.connect(_close)
	header.add_child(close)
	return header


func _build_details(panel: PanelContainer) -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	panel.add_child(margin)

	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 8)
	margin.add_child(_details)

	_detail_icon = TextureRect.new()
	_detail_icon.custom_minimum_size = Vector2(0, 118)
	_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_details.add_child(_detail_icon)

	_detail_title = Label.new()
	_detail_title.add_theme_font_size_override("font_size", 21)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_detail_title, "gold")
	_details.add_child(_detail_title)

	_detail_tags = Label.new()
	_detail_tags.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_detail_tags, "cool")
	_details.add_child(_detail_tags)

	var rule := ColorRect.new()
	UiStyle.apply_rule(rule, 0.22)
	rule.custom_minimum_size = Vector2(0, 1)
	_details.add_child(rule)

	_detail_desc = Label.new()
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_desc.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(_detail_desc, "body")
	_detail_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_child(_detail_desc)

	_detail_reward = Label.new()
	_detail_reward.add_theme_font_size_override("font_size", 13)
	UiStyle.apply_label(_detail_reward, "gold")
	_details.add_child(_detail_reward)

	_detail_quest = Label.new()
	_detail_quest.add_theme_font_size_override("font_size", 12)
	_detail_quest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_detail_quest, "cool")
	_details.add_child(_detail_quest)

	_detail_best = Label.new()
	_detail_best.add_theme_font_size_override("font_size", 12)
	UiStyle.apply_label(_detail_best, "muted")
	_details.add_child(_detail_best)

	_start = Button.new()
	_start.custom_minimum_size = Vector2(0, 44)
	_start.add_theme_font_size_override("font_size", 17)
	UiStyle.apply_button(_start)
	_start.pressed.connect(func() -> void: _select(_focused))
	_details.add_child(_start)


func _show_details(id: String) -> void:
	if _detail_title == null:
		return
	_detail_title.text = Catalog.mission_title(id)
	_detail_tags.text = Catalog.mission_tags(id)
	_detail_desc.text = Catalog.mission_description(id)
	_detail_reward.text = "Награда: %d углей" % Catalog.mission_ember_reward(id, 1)
	var qs := Quests.mission_quest_state(id)
	var parts: Array[String] = []
	if int(qs["claimable"]) > 0:
		parts.append("готово к сдаче: %d (J)" % int(qs["claimable"]))
	if int(qs["active"]) > 0:
		parts.append("активных: %d" % int(qs["active"]))
	if int(qs["available"]) > 0:
		parts.append("доступно побочных: %d" % int(qs["available"]))
	_detail_quest.text = "Квесты: " + " · ".join(parts) if not parts.is_empty() else "Квестов для этой локации нет"
	_detail_quest.add_theme_color_override("font_color",
		UiStyle.GOLD if int(qs["claimable"]) > 0 else UiStyle.COOL_GRAY)
	var best := Progress.best_time(id)
	_detail_best.text = ("Лучшее время: %d с" % int(best)) if best > 0.0 else "Ещё не пройдена"
	var icon_path := "res://assets/ui/missions/%s.png" % id
	_detail_icon.texture = load(icon_path) if ResourceLoader.exists(icon_path) else null
	_start.text = "НАЧАТЬ МИССИЮ" if launch_on_select else "ВЫБРАТЬ"
	_refresh_counter()


func _focus(id: String) -> void:
	_focused = id
	Game.selected_mission_id = id
	_map.set_selected(id)
	_show_details(id)


func _on_node_chosen(id: String) -> void:
	if id == _focused:
		_select(id)
	else:
		_focus(id)


func _on_node_focused(id: String) -> void:
	# Hover только показывает детали, выбор — по клику.
	_show_details(id)


func _refresh_counter() -> void:
	if _counter == null:
		return
	var done := 0
	var ids := Catalog.mission_list()
	for id in ids:
		if Progress.completed(id):
			done += 1
	_counter.text = "пройдено %d / %d" % [done, ids.size()]


func _select(id: String) -> void:
	if id == "":
		return
	Game.selected_mission_id = id
	if launch_on_select:
		if not preserve_continue:
			Game.continue_from_save = false
		Game.new_game_intro = false
		Game.after_tutorial = false
		closed.emit()
		get_tree().change_scene_to_file("res://main.tscn")
		return
	closed.emit()
	queue_free()


func _close() -> void:
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		_select(_focused)
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
		var ids := Catalog.mission_list()
		var idx := ids.find(_focused)
		if idx < 0:
			idx = 0
		idx = posmod(idx + (1 if event.keycode == KEY_RIGHT else -1), ids.size())
		_focus(ids[idx])
		get_viewport().set_input_as_handled()
