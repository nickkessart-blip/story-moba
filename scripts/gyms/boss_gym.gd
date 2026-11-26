extends Node3D
## Гимназия босса: арена, неуязвимый игрок и босс с живыми слайдерами
## радиуса, интервала и времени телеграфа. Запуск:
##   run.bat res://scenes/gyms/boss_gym.tscn

var boss: Boss
var player: Hero
var _labels: Dictionary = {}


func _ready() -> void:
	Game.net_mode = "solo"
	Game.start_match(1)

	player = Hero.new()
	player.hero_def = Catalog.hero_by_id("atlas")
	player.team = 0
	player.is_player = true
	player.is_local = true
	add_child(player)
	player.global_position = Vector3(-4.0, 0.0, 0.0)
	player.invulnerable = true

	var cam := CameraRig.new()
	cam.target = player
	add_child(cam)

	boss = Boss.new()
	boss.team = 1
	boss.body_color = Color(0.78, 0.22, 0.28)
	add_child(boss)
	boss.global_position = Vector3(4.0, 0.0, 0.0)
	boss.max_hp = 100000.0
	boss.set_hp(100000.0)

	_build_ui()

	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(3.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)

	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.09, 0.94)
	style.border_color = Color(0.85, 0.7, 0.3, 0.7)
	style.set_border_width_all(2)
	style.set_content_margin_all(14)
	panel.add_theme_stylebox_override("panel", style)
	layer.add_child(panel)
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(360, 0)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	var title := Label.new()
	title.text = "ГИМНАЗИЯ БОССА"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	box.add_child(title)

	_slider(box, "radius", "Радиус слэма", 2.0, 8.0, boss.slam_radius)
	_slider(box, "interval", "Интервал, с", 2.0, 12.0, boss.slam_interval)
	_slider(box, "telegraph", "Телеграф, с", 0.3, 2.5, boss.telegraph_time)

	var reset := Button.new()
	reset.text = "Сбросить бой"
	reset.custom_minimum_size = Vector2(0, 34)
	reset.pressed.connect(_reset)
	box.add_child(reset)

	var hint := Label.new()
	hint.text = "Игрок неуязвим. Босс не умирает. Крути слайдеры и смотри телеграф."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.6, 0.65, 0.7))
	box.add_child(hint)


func _slider(parent: VBoxContainer, key: String, title: String, minv: float, maxv: float, value: float) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)

	var label := Label.new()
	label.text = title
	label.custom_minimum_size = Vector2(120, 0)
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = minv
	slider.max_value = maxv
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(130, 22)
	row.add_child(slider)

	var value_label := Label.new()
	value_label.text = "%.2f" % value
	value_label.custom_minimum_size = Vector2(48, 0)
	row.add_child(value_label)
	_labels[key] = value_label

	slider.value_changed.connect(func(v: float) -> void:
		value_label.text = "%.2f" % v
		_on_slider(key, v)
	)


func _on_slider(key: String, value: float) -> void:
	if boss == null:
		return
	match key:
		"radius":
			boss.slam_radius = value
		"interval":
			boss.slam_interval = value
		"telegraph":
			boss.telegraph_time = value


func _reset() -> void:
	if boss == null:
		return
	boss.global_position = Vector3(4.0, 0.0, 0.0)
	boss.set_hp(100000.0)
	boss._slam_cd = 3.0
	player.global_position = Vector3(-4.0, 0.0, 0.0)
