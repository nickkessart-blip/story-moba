extends Control
## Главное меню: портрет героя, продолжение, новая игра, выбор героя и миссии.

var _portrait: TextureRect


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Music.play_calm()

	var bg := ColorRect.new()
	bg.color = Color(0.055, 0.07, 0.085)
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)

	_portrait = TextureRect.new()
	_portrait.custom_minimum_size = Vector2(150, 150)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(_portrait)
	_update_portrait()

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
	mission_button.pressed.connect(_open_missions.bind(mission_button))
	box.add_child(mission_button)

	var hub_button := _button("Лагерь")
	hub_button.pressed.connect(_on_hub)
	box.add_child(hub_button)

	var host_button := _button("Кооп: хост")
	host_button.pressed.connect(_on_coop_host)
	box.add_child(host_button)

	var join_button := _button("Кооп: подключиться")
	join_button.pressed.connect(_on_coop_join)
	box.add_child(join_button)

	if OS.get_environment("MISSIONS") == "1":
		_open_missions(mission_button)

	var cont := _button("Продолжить")
	cont.disabled = not SaveGame.has_save()
	cont.pressed.connect(_on_continue)
	box.add_child(cont)

	var new_game := _button("Новая игра", true)
	new_game.pressed.connect(_on_new_game)
	box.add_child(new_game)

	var quit := _button("Выход")
	quit.add_theme_font_size_override("font_size", 13)
	quit.custom_minimum_size = Vector2(0, 28)
	quit.modulate = Color(1, 1, 1, 0.65)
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

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		_capture(capture)


func _update_portrait() -> void:
	var texture := Portraits.for_hero(Game.selected_hero_id)
	_portrait.texture = texture
	_portrait.visible = texture != null


func _capture(path: String) -> void:
	await get_tree().create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE %s" % path)
	get_tree().quit()


func _button(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 18)

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.13, 0.15)
	normal.border_color = Color(0.85, 0.7, 0.3) if primary else Color(0.22, 0.24, 0.27)
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(4)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.17, 0.18, 0.2)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.09, 0.1, 0.11)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.pressed.connect(func() -> void: Sfx.play("click"))
	return b


func _on_continue() -> void:
	Net.leave()
	Game.continue_from_save = true
	get_tree().change_scene_to_file("res://main.tscn")


func _cycle_hero(button: Button) -> void:
	var ids := Catalog.hero_list()
	var index := ids.find(Game.selected_hero_id)
	index = (index + 1) % ids.size()
	Game.selected_hero_id = ids[index]
	Game.skin_index = Progress.skin_index(Game.selected_hero_id)
	button.text = "Герой: %s" % Catalog.hero_by_id(Game.selected_hero_id).display_name
	_update_portrait()


func _open_missions(button: Button) -> void:
	var select := MissionSelectUI.new()
	add_child(select)
	select.closed.connect(func() -> void:
		button.text = "Миссия: %s" % Catalog.mission_title(Game.selected_mission_id)
	)


func _on_hub() -> void:
	Net.leave()
	Game.net_mode = "solo"
	get_tree().change_scene_to_file("res://scenes/world/hub.tscn")


func _on_coop_host() -> void:
	if Net.host_game() != OK:
		return
	Game.net_mode = "host"
	Game.net_seed = randi()
	Game.host_hero = Game.selected_hero_id
	Game.client_hero = "rin" if Game.host_hero != "rin" else "atlas"
	Game.net_epoch = Net.epoch
	get_tree().change_scene_to_file("res://main.tscn")


func _on_coop_join() -> void:
	Net.join_game()


func _on_new_game() -> void:
	Net.leave()
	SaveGame.clear()
	Game.continue_from_save = false
	get_tree().change_scene_to_file("res://main.tscn")
