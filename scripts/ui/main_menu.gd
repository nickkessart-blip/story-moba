extends Control
## Главное меню: портрет героя, продолжение, новая игра, выбор героя и миссии.
## Фон — keyart (jpg/png/webp) или процедурное небо с силуэтами руин.

const KEYART_PATHS := [
	"res://assets/ui/menu_keyart.jpg",
	"res://assets/ui/menu_keyart.png",
	"res://assets/ui/menu_keyart.webp",
]

var _portrait: TextureRect
var _portrait_holder: Control
var _portrait_glow: TextureRect
var _title_glow: TextureRect
var _art: TextureRect
var _time := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	Music.play_menu()
	Ambience.play_menu()
	_build_background()

	# Полупрозрачная панель под кнопками: читаемость на светлом арте.
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.015, 0.025, 0.04, 0.62)
	panel_style.border_color = Color(0.85, 0.68, 0.32, 0.20)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(14)
	panel_style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	panel_style.shadow_size = 20
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -218
	panel.offset_top = -322
	panel.offset_right = 218
	panel.offset_bottom = 322

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(360, 0)
	box.add_theme_constant_override("separation", 6)
	center.add_child(box)

	_build_portrait(box)
	_build_title(box)

	var sub := Label.new()
	sub.text = "Пролог: прорыв"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.72, 0.78, 0.82))
	sub.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	sub.add_theme_constant_override("shadow_offset_x", 1)
	sub.add_theme_constant_override("shadow_offset_y", 1)
	box.add_child(sub)

	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 10)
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

	var settings_button := _button("Настройки")
	settings_button.pressed.connect(_on_settings)
	box.add_child(settings_button)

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
	quit.add_theme_font_size_override("font_size", 12)
	quit.custom_minimum_size = Vector2(0, 28)
	quit.modulate = Color(1, 1, 1, 0.7)
	quit.pressed.connect(func() -> void: get_tree().quit())
	box.add_child(quit)

	var hint := Label.new()
	hint.text = "ПКМ — идти · ЛКМ — цель · QWER — скиллы · F3 — FPS"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(360, 32)
	hint.add_theme_color_override("font_color", Color(0.58, 0.64, 0.7))
	hint.add_theme_font_size_override("font_size", 12)
	box.add_child(hint)

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		_capture(capture)
	if OS.get_environment("SHOW_UI") == "settings":
		_on_settings.call_deferred()


func _process(delta: float) -> void:
	_time += delta
	if _art != null and is_instance_valid(_art):
		var dx := sin(_time * 0.045) * 12.0
		var dy := cos(_time * 0.033) * 8.0
		_art.offset_left = -32.0 + dx
		_art.offset_top = -26.0 + dy
		_art.offset_right = 32.0 + dx
		_art.offset_bottom = 26.0 + dy
		_art.pivot_offset = _art.size * 0.5
		var s := 1.02 + sin(_time * 0.028) * 0.012
		_art.scale = Vector2(s, s)
	if _portrait != null and is_instance_valid(_portrait):
		_portrait.position = Vector2(122.0, 6.0 + sin(_time * 1.1) * 4.0)
	if _portrait_glow != null and is_instance_valid(_portrait_glow):
		_portrait_glow.modulate.a = 0.7 + sin(_time * 1.45) * 0.14
	if _title_glow != null and is_instance_valid(_title_glow):
		_title_glow.modulate.a = 0.75 + sin(_time * 1.7 + 0.6) * 0.12


func _build_portrait(box: VBoxContainer) -> void:
	_portrait_holder = Control.new()
	_portrait_holder.custom_minimum_size = Vector2(360, 128)
	_portrait_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_portrait_holder)

	_portrait_glow = TextureRect.new()
	_portrait_glow.texture = EnvKit.radial_texture(128, Color(1.0, 0.78, 0.38, 0.34))
	_portrait_glow.position = Vector2(80.0, -36.0)
	_portrait_glow.size = Vector2(200.0, 200.0)
	_portrait_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_holder.add_child(_portrait_glow)

	# Тёмная рамка с золотым кантом: портрет читается как карточка героя.
	var frame := Panel.new()
	frame.position = Vector2(114.0, -2.0)
	frame.size = Vector2(132.0, 132.0)
	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.02, 0.035, 0.05, 0.92)
	frame_style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	frame_style.set_border_width_all(2)
	frame_style.set_corner_radius_all(10)
	frame.add_theme_stylebox_override("panel", frame_style)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_holder.add_child(frame)

	_portrait = TextureRect.new()
	_portrait.position = Vector2(122.0, 6.0)
	_portrait.size = Vector2(116.0, 116.0)
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait_holder.add_child(_portrait)
	_update_portrait()


func _build_title(box: VBoxContainer) -> void:
	var wrap := Control.new()
	wrap.custom_minimum_size = Vector2(360, 60)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(wrap)

	_title_glow = TextureRect.new()
	_title_glow.texture = EnvKit.radial_texture(128, Color(1.0, 0.76, 0.34, 0.30))
	_title_glow.position = Vector2(20.0, -18.0)
	_title_glow.size = Vector2(320.0, 96.0)
	_title_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_title_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_title_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(_title_glow)

	# Слой-подсветка: тот же текст, размытый альфой (без environment glow).
	var ghost := Label.new()
	ghost.text = "STORY MOBA"
	ghost.position = Vector2(0.0, 2.0)
	ghost.size = Vector2(360.0, 58.0)
	ghost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ghost.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ghost.add_theme_font_size_override("font_size", 44)
	ghost.add_theme_color_override("font_color", Color(1.0, 0.72, 0.30, 0.18))
	ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(ghost)

	var title := Label.new()
	title.text = "STORY MOBA"
	title.size = Vector2(360.0, 58.0)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color(1.0, 0.90, 0.68))
	title.add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.0, 0.95))
	title.add_theme_constant_override("shadow_offset_x", 2)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_outline_color", Color(0.12, 0.07, 0.02, 0.8))
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(title)


# --- ФОН ---------------------------------------------------------------------

func _build_background() -> void:
	var keyart := _load_keyart()
	if keyart != null:
		var clip := Control.new()
		clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		clip.clip_contents = true
		add_child(clip)

		_art = TextureRect.new()
		_art.texture = keyart
		_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_art.offset_left = -32.0
		_art.offset_top = -26.0
		_art.offset_right = 32.0
		_art.offset_bottom = 26.0
		clip.add_child(_art)
	else:
		_procedural_sky()
		_procedural_moon()
		_procedural_ruins()

	# Затемнение к низу: кнопки и подписи читаются на любом арте.
	_texture_layer(EnvKit.gradient_texture(
		[Color(0.01, 0.02, 0.04, 0.48), Color(0.012, 0.025, 0.04, 0.44), Color(0.006, 0.012, 0.022, 0.86)],
		[0.0, 0.45, 1.0],
		true,
		64
	))
	_add_fog()
	_add_embers()
	_texture_layer(EnvKit.gradient_vignette(Color(0.0, 0.0, 0.0, 0.0), Color(0.004, 0.008, 0.014, 0.9)))


func _load_keyart() -> Texture2D:
	for path in KEYART_PATHS:
		if ResourceLoader.exists(path):
			var res = load(path)
			if res is Texture2D:
				return res
		# Файл мог появиться без импорта — читаем напрямую.
		if FileAccess.file_exists(path):
			var img := Image.new()
			if img.load(path) == OK:
				return ImageTexture.create_from_image(img)
	return null


func _procedural_sky() -> void:
	_texture_layer(EnvKit.gradient_texture(
		[Color(0.015, 0.030, 0.070), Color(0.055, 0.085, 0.135), Color(0.36, 0.22, 0.19), Color(0.06, 0.05, 0.075), Color(0.012, 0.018, 0.030)],
		[0.0, 0.42, 0.68, 0.82, 1.0],
		true,
		128
	))


func _procedural_moon() -> void:
	var glow := TextureRect.new()
	glow.texture = EnvKit.radial_texture(128, Color(0.62, 0.07, 0.10, 0.50))
	glow.position = Vector2(860.0, 30.0)
	glow.size = Vector2(380.0, 380.0)
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_SCALE
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(glow)

	var core := TextureRect.new()
	core.texture = EnvKit.radial_texture(128, Color(0.86, 0.16, 0.20, 0.95))
	core.position = Vector2(975.0, 145.0)
	core.size = Vector2(170.0, 170.0)
	core.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	core.stretch_mode = TextureRect.STRETCH_SCALE
	core.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(core)


func _procedural_ruins() -> void:
	var far := PackedVector2Array([
		Vector2(0, 548), Vector2(150, 462), Vector2(310, 512), Vector2(470, 438),
		Vector2(640, 500), Vector2(820, 430), Vector2(990, 492), Vector2(1140, 440),
		Vector2(1280, 480), Vector2(1280, 720), Vector2(0, 720),
	])
	_polygon(far, Color(0.025, 0.040, 0.060, 0.96))

	var near := PackedVector2Array([
		Vector2(0, 612), Vector2(170, 552), Vector2(330, 600), Vector2(520, 532),
		Vector2(700, 586), Vector2(900, 540), Vector2(1080, 598), Vector2(1280, 556),
		Vector2(1280, 720), Vector2(0, 720),
	])
	_polygon(near, Color(0.012, 0.022, 0.034, 1.0))

	# Ломаные башни слева и справа — силуэт руин, а не ровный блок.
	_polygon(PackedVector2Array([
		Vector2(96, 720), Vector2(96, 336), Vector2(126, 336), Vector2(126, 300),
		Vector2(152, 300), Vector2(152, 352), Vector2(178, 352), Vector2(178, 286),
		Vector2(206, 286), Vector2(206, 350), Vector2(236, 350), Vector2(236, 720),
	]), Color(0.010, 0.018, 0.028, 1.0))
	_polygon(PackedVector2Array([
		Vector2(1036, 720), Vector2(1036, 372), Vector2(1068, 372), Vector2(1068, 324),
		Vector2(1098, 324), Vector2(1098, 386), Vector2(1132, 386), Vector2(1132, 720),
	]), Color(0.010, 0.018, 0.028, 1.0))
	_polygon(PackedVector2Array([
		Vector2(330, 720), Vector2(330, 566), Vector2(356, 566), Vector2(356, 540),
		Vector2(386, 540), Vector2(386, 720),
	]), Color(0.012, 0.020, 0.030, 1.0))


func _polygon(points: PackedVector2Array, color: Color) -> void:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	add_child(poly)


func _add_fog() -> void:
	var fog := CPUParticles2D.new()
	fog.amount = 12
	fog.lifetime = 24.0
	fog.preprocess = 12.0
	fog.randomness = 0.8
	fog.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	fog.emission_rect_extents = Vector2(760.0, 70.0)
	fog.position = Vector2(640.0, 566.0)
	fog.direction = Vector2(1.0, 0.0)
	fog.spread = 6.0
	fog.gravity = Vector2(0.0, -0.8)
	fog.initial_velocity_min = 4.0
	fog.initial_velocity_max = 13.0
	fog.scale_amount_min = 4.0
	fog.scale_amount_max = 8.0
	fog.color = Color(0.55, 0.66, 0.78, 0.055)
	fog.texture = EnvKit.soft_texture(64, Color.WHITE)
	fog.local_coords = false
	add_child(fog)


func _add_embers() -> void:
	var embers := CPUParticles2D.new()
	embers.amount = 38
	embers.lifetime = 7.0
	embers.preprocess = 3.0
	embers.randomness = 0.9
	embers.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	embers.emission_rect_extents = Vector2(640.0, 20.0)
	embers.position = Vector2(640.0, 700.0)
	embers.direction = Vector2(0.0, -1.0)
	embers.spread = 18.0
	embers.gravity = Vector2(7.0, -20.0)
	embers.initial_velocity_min = 12.0
	embers.initial_velocity_max = 30.0
	embers.scale_amount_min = 0.035
	embers.scale_amount_max = 0.075
	embers.color = Color(1.0, 0.62, 0.22, 0.85)
	embers.texture = EnvKit.soft_texture(64, Color.WHITE)
	embers.local_coords = false
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	embers.material = add_mat
	add_child(embers)


func _texture_layer(tex: Texture2D) -> TextureRect:
	var layer := TextureRect.new()
	layer.texture = tex
	layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	layer.stretch_mode = TextureRect.STRETCH_SCALE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layer)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return layer


# --- ПОРТРЕТ / ЗАХВАТ --------------------------------------------------------

func _update_portrait() -> void:
	var texture := Portraits.for_hero(Game.selected_hero_id)
	_portrait.texture = texture
	_portrait.visible = texture != null


func _capture(path: String) -> void:
	var delay := 0.4
	var raw := OS.get_environment("CAPTURE_DELAY")
	if raw != "" and raw.is_valid_float():
		delay = maxf(raw.to_float(), 0.05)
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("CAPTURE %s" % path)
	get_tree().quit()


# --- КНОПКИ ------------------------------------------------------------------

func _button(text: String, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(360, 40)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", Color(0.90, 0.93, 0.97))
	b.add_theme_color_override("font_hover_color", Color(1.0, 0.88, 0.56))
	b.add_theme_color_override("font_pressed_color", Color(0.95, 0.80, 0.45))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.50, 0.55))
	b.focus_mode = Control.FOCUS_ALL

	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.072, 0.092, 0.84)
	normal.border_color = Color(0.88, 0.70, 0.34, 0.9) if primary else Color(0.30, 0.38, 0.45, 0.70)
	normal.set_border_width_all(2 if primary else 1)
	normal.set_corner_radius_all(7)
	normal.shadow_color = Color(0.0, 0.0, 0.0, 0.40)
	normal.shadow_size = 6

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.105, 0.135, 0.165, 0.94)
	hover.border_color = Color(1.0, 0.80, 0.42, 0.95)
	hover.set_border_width_all(2)
	hover.shadow_color = Color(1.0, 0.70, 0.25, 0.22)
	hover.shadow_size = 9

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.032, 0.045, 0.060, 0.96)
	pressed.border_color = Color(0.90, 0.70, 0.36, 0.85)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.035, 0.045, 0.055, 0.55)
	disabled.border_color = Color(0.22, 0.27, 0.32, 0.45)
	disabled.shadow_size = 0

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", hover)
	b.add_theme_stylebox_override("disabled", disabled)

	b.pressed.connect(func() -> void: Sfx.play("click"))
	b.resized.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	b.mouse_entered.connect(_animate_button.bind(b, true))
	b.mouse_exited.connect(_animate_button.bind(b, false))
	return b


func _animate_button(b: Button, hover: bool) -> void:
	if b == null or not is_instance_valid(b):
		return
	var old = b.get_meta("hover_tween", null)
	if old is Tween and old.is_valid():
		old.kill()
	var tw := b.create_tween()
	tw.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(b, "scale", Vector2(1.035, 1.035) if hover else Vector2.ONE, 0.12)
	b.set_meta("hover_tween", tw)


# --- ЛОГИКА МЕНЮ -------------------------------------------------------------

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


func _on_settings() -> void:
	var ui := SettingsUI.new()
	add_child(ui)


func _on_new_game() -> void:
	Net.leave()
	SaveGame.clear()
	Game.continue_from_save = false
	get_tree().change_scene_to_file("res://main.tscn")
