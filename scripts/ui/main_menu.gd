extends Control
## Главное меню: продолжить / новая игра / выход.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.07, 0.085)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)

	var title := Label.new()
	title.text = "STORY MOBA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Пролог: прорыв"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.7, 0.75, 0.8))
	box.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 16)
	box.add_child(gap)

	var hero_button := _button("Герой: %s" % Catalog.hero_by_id(Game.selected_hero_id).display_name)
	hero_button.pressed.connect(_cycle_hero.bind(hero_button))
	box.add_child(hero_button)

	var mission_button := _button("Миссия: %s" % Catalog.mission_title(Game.selected_mission_id))
	mission_button.pressed.connect(_cycle_mission.bind(mission_button))
	box.add_child(mission_button)

	var cont := _button("Продолжить")
	cont.disabled = not SaveGame.has_save()
	cont.pressed.connect(_on_continue)
	box.add_child(cont)

	var new_game := _button("Новая игра")
	new_game.pressed.connect(_on_new_game)
	box.add_child(new_game)

	var quit := _button("Выход")
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)

	var hint := Label.new()
	hint.text = "ПКМ — идти, ЛКМ — цель, Q/W/E/R — способности, F3 — FPS"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(340, 40)
	hint.add_theme_color_override("font_color", Color(0.55, 0.6, 0.65))
	hint.add_theme_font_size_override("font_size", 13)
	box.add_child(hint)


func _button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 18)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


func _on_continue() -> void:
	Game.continue_from_save = true
	get_tree().change_scene_to_file("res://main.tscn")


func _cycle_hero(button: Button) -> void:
	var ids := Catalog.hero_list()
	var index := ids.find(Game.selected_hero_id)
	index = (index + 1) % ids.size()
	Game.selected_hero_id = ids[index]
	button.text = "Герой: %s" % Catalog.hero_by_id(Game.selected_hero_id).display_name


func _cycle_mission(button: Button) -> void:
	var ids := Catalog.mission_list()
	var index := ids.find(Game.selected_mission_id)
	index = (index + 1) % ids.size()
	Game.selected_mission_id = ids[index]
	button.text = "Миссия: %s" % Catalog.mission_title(Game.selected_mission_id)


func _on_new_game() -> void:
	SaveGame.clear()
	Game.continue_from_save = false
	get_tree().change_scene_to_file("res://main.tscn")
