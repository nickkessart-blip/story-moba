class_name SettingsUI
extends CanvasLayer
## Настройки: громкость музыки/SFX/эмбиента и тряска камеры. Сохраняются сразу.

signal closed

const GOLD := Color(0.85, 0.7, 0.3)
const CAPS := [0, 30, 60, 120]
const CAP_NAMES := ["Без лимита", "30", "60", "120"]
const SCALES := [1.0, 0.9, 0.8, 0.7, 0.6]
const SCALE_NAMES := ["100%", "90%", "80%", "70%", "60% (низкое)"]

var _fps_opt: OptionButton
var _scale_opt: OptionButton
var _particles_toggle: CheckButton
var _minimap_toggle: CheckButton
var _fog_toggle: CheckButton


func _ready() -> void:
	layer = 80
	process_mode = Node.PROCESS_MODE_ALWAYS

	var dim := ColorRect.new()
	dim.color = Color(0.012, 0.018, 0.028, 0.86)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(470, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.045, 0.06, 0.08, 0.97)
	style.border_color = Color(0.85, 0.7, 0.3, 0.55)
	style.set_border_width_all(1)
	style.border_width_top = 3
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22)
	style.shadow_color = Color(0, 0, 0, 0.6)
	style.shadow_size = 20
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title := Label.new()
	title.text = "НАСТРОЙКИ"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)

	var rule := ColorRect.new()
	rule.color = Color(0.85, 0.7, 0.3, 0.25)
	rule.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule)

	box.add_child(_volume_row("Музыка", Settings.music, Settings.set_music))
	box.add_child(_volume_row("Звуки", Settings.sfx, Settings.set_sfx))
	box.add_child(_volume_row("Окружение", Settings.ambience, Settings.set_ambience))

	var shake := CheckButton.new()
	shake.text = "Тряска камеры"
	shake.button_pressed = Settings.shake > 0.5
	shake.add_theme_font_size_override("font_size", 15)
	shake.toggled.connect(func(on: bool) -> void: Settings.set_shake(on))
	box.add_child(shake)

	var rule2 := ColorRect.new()
	rule2.color = Color(0.85, 0.7, 0.3, 0.18)
	rule2.custom_minimum_size = Vector2(0, 1)
	box.add_child(rule2)

	var perf := Label.new()
	perf.text = "ПРОИЗВОДИТЕЛЬНОСТЬ"
	perf.add_theme_font_size_override("font_size", 12)
	perf.add_theme_color_override("font_color", Color(0.6, 0.67, 0.74))
	box.add_child(perf)

	var fps_row := HBoxContainer.new()
	fps_row.add_theme_constant_override("separation", 12)
	var fps_label := Label.new()
	fps_label.text = "Лимит FPS"
	fps_label.custom_minimum_size = Vector2(130, 0)
	fps_label.add_theme_font_size_override("font_size", 15)
	fps_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fps_row.add_child(fps_label)
	var caps := [0, 30, 60, 120]
	var cap_names := ["Без лимита", "30", "60", "120"]
	var fps_opt := OptionButton.new()
	fps_opt.custom_minimum_size = Vector2(170, 30)
	fps_opt.add_theme_font_size_override("font_size", 14)
	for i in caps.size():
		fps_opt.add_item(cap_names[i], caps[i])
	fps_opt.selected = maxi(0, caps.find(Settings.fps_cap))
	fps_opt.item_selected.connect(func(index: int) -> void: Settings.set_fps_cap(caps[index]))
	fps_row.add_child(fps_opt)
	box.add_child(fps_row)
	_fps_opt = fps_opt

	var scale_row := HBoxContainer.new()
	scale_row.add_theme_constant_override("separation", 12)
	var scale_label := Label.new()
	scale_label.text = "Качество 3D"
	scale_label.custom_minimum_size = Vector2(130, 0)
	scale_label.add_theme_font_size_override("font_size", 15)
	scale_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	scale_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	scale_row.add_child(scale_label)
	var scale_opt := OptionButton.new()
	scale_opt.custom_minimum_size = Vector2(170, 30)
	scale_opt.add_theme_font_size_override("font_size", 14)
	for i in SCALES.size():
		scale_opt.add_item(SCALE_NAMES[i], i)
	scale_opt.selected = _scale_index(Settings.render_scale)
	scale_opt.item_selected.connect(func(index: int) -> void: Settings.set_render_scale(SCALES[index]))
	scale_row.add_child(scale_opt)
	box.add_child(scale_row)
	_scale_opt = scale_opt

	var less_particles := CheckButton.new()
	less_particles.text = "Меньше частиц (быстрее)"
	less_particles.button_pressed = Settings.particles < 0.75
	less_particles.add_theme_font_size_override("font_size", 14)
	less_particles.toggled.connect(func(on: bool) -> void: Settings.set_particles(0.5 if on else 1.0))
	box.add_child(less_particles)
	_particles_toggle = less_particles

	var minimap := CheckButton.new()
	minimap.text = "Миникарта"
	minimap.button_pressed = Settings.minimap
	minimap.add_theme_font_size_override("font_size", 14)
	minimap.toggled.connect(func(on: bool) -> void: Settings.set_minimap(on))
	box.add_child(minimap)
	_minimap_toggle = minimap

	var fog := CheckButton.new()
	fog.text = "Туман"
	fog.button_pressed = Settings.fog
	fog.add_theme_font_size_override("font_size", 14)
	fog.toggled.connect(func(on: bool) -> void: Settings.set_fog(on))
	box.add_child(fog)
	_fog_toggle = fog

	var preset_row := HBoxContainer.new()
	preset_row.add_theme_constant_override("separation", 8)
	var preset_label := Label.new()
	preset_label.text = "Пресет"
	preset_label.custom_minimum_size = Vector2(130, 0)
	preset_label.add_theme_font_size_override("font_size", 14)
	preset_label.add_theme_color_override("font_color", Color(0.7, 0.76, 0.82))
	preset_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preset_row.add_child(preset_label)
	var low_btn := Button.new()
	low_btn.text = "Низкое"
	low_btn.custom_minimum_size = Vector2(120, 30)
	low_btn.add_theme_font_size_override("font_size", 13)
	low_btn.pressed.connect(func() -> void:
		Settings.apply_preset(true)
		_sync_controls()
	)
	preset_row.add_child(low_btn)
	var high_btn := Button.new()
	high_btn.text = "Высокое"
	high_btn.custom_minimum_size = Vector2(120, 30)
	high_btn.add_theme_font_size_override("font_size", 13)
	high_btn.pressed.connect(func() -> void:
		Settings.apply_preset(false)
		_sync_controls()
	)
	preset_row.add_child(high_btn)
	box.add_child(preset_row)

	var perf_hint := Label.new()
	perf_hint.text = "Лимит, 3D-масштаб и миникарта — сразу; частицы и туман — в новой сцене."
	perf_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	perf_hint.add_theme_font_size_override("font_size", 11)
	perf_hint.add_theme_color_override("font_color", Color(0.52, 0.58, 0.65))
	box.add_child(perf_hint)

	var hint := Label.new()
	hint.text = "Изменения сохраняются сразу · Esc — закрыть"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.52, 0.58, 0.65))
	box.add_child(hint)

	var close := Button.new()
	close.text = "Готово"
	close.custom_minimum_size = Vector2(0, 38)
	close.add_theme_font_size_override("font_size", 16)
	close.pressed.connect(_close)
	box.add_child(close)


func _volume_row(caption: String, value: float, setter: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var label := Label.new()
	label.text = caption
	label.custom_minimum_size = Vector2(130, 0)
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)

	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(240, 24)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)

	var pct := Label.new()
	pct.text = "%d%%" % int(round(value * 100.0))
	pct.custom_minimum_size = Vector2(48, 0)
	pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	pct.add_theme_font_size_override("font_size", 13)
	pct.add_theme_color_override("font_color", Color(0.68, 0.75, 0.82))
	pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(pct)

	slider.value_changed.connect(func(v: float) -> void:
		setter.call(v)
		pct.text = "%d%%" % int(round(v * 100.0))
	)
	return row


func _sync_controls() -> void:
	if _fps_opt != null:
		_fps_opt.selected = maxi(0, CAPS.find(Settings.fps_cap))
	if _scale_opt != null:
		_scale_opt.selected = _scale_index(Settings.render_scale)
	if _particles_toggle != null:
		_particles_toggle.set_pressed_no_signal(Settings.particles < 0.75)
	if _minimap_toggle != null:
		_minimap_toggle.set_pressed_no_signal(Settings.minimap)
	if _fog_toggle != null:
		_fog_toggle.set_pressed_no_signal(Settings.fog)


func _scale_index(value: float) -> int:
	var best := 0
	var best_delta := 99.0
	for i in SCALES.size():
		var delta := absf(float(SCALES[i]) - value)
		if delta < best_delta:
			best_delta = delta
			best = i
	return best


func _close() -> void:
	Sfx.play("click")
	closed.emit()
	queue_free()


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
