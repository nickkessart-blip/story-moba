extends Control
## Статичные UI-мокапы для выбора направления. MOCKUP=dark|wayfinder|moba.
## Это не игровые экраны, а концепты компоновки/палитры; данные вымышленные.

const KEYART := "res://assets/ui/menu_keyart.jpg"

var mode := "dark"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mode = OS.get_environment("MOCKUP")
	if mode == "":
		mode = "dark"
	_background()
	match mode:
		"wayfinder":
			_wayfinder()
		"moba":
			_moba()
		"mix":
			_mix()
		_:
			_dark()
	_caption()
	var capture := OS.get_environment("CAPTURE")
	if capture != "":
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(capture)
		print("CAPTURE %s" % capture)
		get_tree().quit()


func _background() -> void:
	var art := TextureRect.new()
	if ResourceLoader.exists(KEYART):
		art.texture = load(KEYART)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.modulate = Color(0.38, 0.44, 0.56) if mode == "dark" else Color(0.55, 0.56, 0.64)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var wash := ColorRect.new()
	wash.color = Color(0.005, 0.008, 0.014, 0.72)
	wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(wash)
	wash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _caption() -> void:
	var names := {
		"dark": "A · ТЁМНЫЙ МИНИМАЛИЗМ",
		"wayfinder": "B · WAYFINDER: КАРТОЧКИ И ЦВЕТ",
		"moba": "C · ПЛОТНЫЙ MOBA-HUD",
		"mix": "A+B · ТЁМНАЯ БАЗА + КАРТОЧКИ WAYFINDER",
	}
	_l(self, String(names.get(mode, mode)), Vector2(22, 690), Vector2(500, 22), 12,
		Color(0.85, 0.82, 0.70, 0.85))


# --- helpers ----------------------------------------------------------------

func _p(rect: Rect2, bg: Color, border := Color.TRANSPARENT, radius := 8, bw := 1) -> Panel:
	return _p_in(self, rect, bg, border, radius, bw)


func _p_in(parent: Node, rect: Rect2, bg: Color, border := Color.TRANSPARENT, radius := 8, bw := 1) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 8
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)
	return p


func _l(parent: Node, text: String, pos: Vector2, size: Vector2, fs: int, color: Color,
		align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = size
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.horizontal_alignment = align
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _bar(parent: Node, pos: Vector2, size: Vector2, ratio: float, fill: Color, bg := Color(0.04, 0.06, 0.08, 0.95)) -> void:
	var back := ColorRect.new()
	back.position = pos
	back.size = size
	back.color = bg
	parent.add_child(back)
	var f := ColorRect.new()
	f.position = pos + Vector2(1, 1)
	f.size = Vector2(maxf((size.x - 2) * clampf(ratio, 0.0, 1.0), 0.0), size.y - 2)
	f.color = fill
	parent.add_child(f)


func _icon(parent: Node, path: String, pos: Vector2, size: Vector2) -> void:
	var t := TextureRect.new()
	if ResourceLoader.exists(path):
		t.texture = load(path)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	t.position = pos
	t.size = size
	t.custom_minimum_size = size


func _slot(parent: Node, rect: Rect2, key: String, icon_path: String, border: Color, hotkey := "") -> void:
	var p := _p_in(parent, rect, Color(0.03, 0.04, 0.055, 0.92), border, 8, 2)
	_icon(p, icon_path, Vector2(6, 4), Vector2(rect.size.x - 12, rect.size.y - 32))
	if hotkey != "":
		_l(p, hotkey, Vector2(6, rect.size.y - 18), Vector2(22, 16), 12, Color(1, 0.9, 0.65))
	_l(p, key, Vector2(0, rect.size.y - 30), Vector2(rect.size.x - 6, 14), 8,
		Color(0.72, 0.76, 0.80), HORIZONTAL_ALIGNMENT_RIGHT)


func _node_dot(parent: Node, pos: Vector2, color: Color, r := 5.0) -> void:
	var p := Panel.new()
	p.position = pos - Vector2(r, r)
	p.size = Vector2(r * 2, r * 2)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(r))
	sb.border_color = Color(0, 0, 0, 0.7)
	sb.set_border_width_all(1)
	p.add_theme_stylebox_override("panel", sb)
	parent.add_child(p)


# --- A. dark minimal --------------------------------------------------------

func _dark() -> void:
	var gold := Color(0.85, 0.70, 0.40)
	var cyan := Color(0.42, 0.78, 0.82)
	var panel := Color(0.025, 0.034, 0.045, 0.93)
	var edge := Color(0.34, 0.43, 0.50, 0.65)

	# Герой
	var h := _p(Rect2(18, 18, 330, 132), panel, edge, 10)
	_icon(h, "res://assets/ui/portraits/kenta.svg", Vector2(12, 12), Vector2(86, 108))
	_l(h, "КЭНТА", Vector2(108, 12), Vector2(200, 24), 20, gold)
	_l(h, "ур. 7 · Школа Волка", Vector2(108, 36), Vector2(200, 18), 12, Color(0.62, 0.68, 0.72))
	_bar(h, Vector2(108, 62), Vector2(204, 14), 0.78, Color(0.76, 0.28, 0.24))
	_bar(h, Vector2(108, 80), Vector2(204, 10), 0.55, cyan)
	_l(h, "384 / 492", Vector2(314, 62), Vector2(12, 14), 9, Color.WHITE)
	_l(h, "Клинок разлома · +9% урона", Vector2(108, 98), Vector2(206, 16), 10, Color(0.54, 0.60, 0.64))

	# Цель этапа и таймер
	var obj := _p(Rect2(404, 18, 472, 54), panel, edge, 8)
	_l(obj, "ЭТАП 2 / 4 · ЭЛИТА", Vector2(14, 6), Vector2(220, 18), 11, Color(0.55, 0.62, 0.68))
	_l(obj, "Убить вампира и его свиту", Vector2(14, 24), Vector2(300, 22), 16, Color(0.92, 0.90, 0.82))
	_l(obj, "12:48", Vector2(390, 12), Vector2(70, 30), 24, gold, HORIZONTAL_ALIGNMENT_RIGHT)

	# Квесты
	var q := _p(Rect2(954, 18, 308, 150), panel, edge, 8)
	_l(q, "ЖУРНАЛ", Vector2(14, 8), Vector2(200, 16), 10, Color(0.55, 0.62, 0.68))
	_l(q, "◆ Затонувшие катакомбы", Vector2(14, 26), Vector2(280, 20), 14, cyan)
	_l(q, "Убито нежити  12 / 20", Vector2(14, 50), Vector2(280, 18), 12, Color(0.82, 0.84, 0.80))
	_bar(q, Vector2(14, 72), Vector2(280, 6), 0.6, cyan)
	_l(q, "! Награда к сдаче: 1 (J)", Vector2(14, 86), Vector2(280, 18), 12, gold)
	_l(q, "Побочная цель: спасти жителей", Vector2(14, 108), Vector2(280, 18), 11, Color(0.58, 0.64, 0.66))
	_l(q, "←  M — карта   I — сумка", Vector2(14, 128), Vector2(280, 14), 10, Color(0.42, 0.48, 0.52))

	# Способности
	var bar := _p(Rect2(422, 604, 436, 96), panel, edge, 10)
	var keys := ["Q", "W", "E", "R"]
	for i in 4:
		_slot(bar, Rect2(14 + i * 104, 10, 92, 74), ["Насмешка", "Щит", "Рывок", "Удар"][i],
			"res://assets/ui/icons/kenta_%s.png" % ["q", "w", "e", "r"][i], gold if i < 3 else Color(0.85, 0.5, 0.25), keys[i])
	_l(bar, "Q  W  E  R   ·   Space — рывок", Vector2(120, 86), Vector2(260, 12), 9, Color(0.45, 0.51, 0.55), HORIZONTAL_ALIGNMENT_CENTER)

	# Миникарта
	var m := _p(Rect2(1054, 530, 208, 168), panel, edge, 8)
	_l(m, "КАРТА", Vector2(10, 6), Vector2(80, 14), 9, Color(0.52, 0.58, 0.62))
	_node_dot(m, Vector2(50, 58), Color(0.85, 0.35, 0.30))
	_node_dot(m, Vector2(98, 44), Color(0.85, 0.35, 0.30))
	_node_dot(m, Vector2(152, 82), Color(0.55, 0.82, 0.50))
	_node_dot(m, Vector2(76, 108), Color(0.42, 0.78, 0.82), 7.0)
	_l(m, "Кэнта", Vector2(86, 96), Vector2(90, 14), 9, cyan)
	_l(m, "Сундук отряда", Vector2(10, 140), Vector2(180, 14), 9, Color(0.62, 0.76, 0.90))


# --- B. wayfinder -----------------------------------------------------------

func _wayfinder() -> void:
	var teal := Color(0.22, 0.82, 0.78)
	var violet := Color(0.58, 0.44, 0.98)
	var gold := Color(1.0, 0.80, 0.42)
	var panel := Color(0.045, 0.070, 0.085, 0.92)
	var edge := Color(0.32, 0.78, 0.74, 0.55)

	_l(self, "ПАВШАЯ ЦИТАДЕЛЬ", Vector2(0, 22), Vector2(1280, 48), 38, Color(0.96, 0.92, 0.82), HORIZONTAL_ALIGNMENT_CENTER)
	_l(self, "Последний оплот разлома · Хранитель у ворот", Vector2(0, 70), Vector2(1280, 22), 15, teal, HORIZONTAL_ALIGNMENT_CENTER)

	var h := _p(Rect2(20, 502, 360, 190), panel, edge, 14, 2)
	_icon(h, "res://assets/ui/portraits/kenta.svg", Vector2(14, 14), Vector2(100, 124))
	_l(h, "КЭНТА", Vector2(126, 14), Vector2(200, 28), 23, gold)
	_l(h, "Школа Волка · ур. 7", Vector2(126, 42), Vector2(210, 18), 12, Color(0.68, 0.78, 0.78))
	_bar(h, Vector2(126, 72), Vector2(210, 16), 0.78, Color(0.90, 0.30, 0.28))
	_bar(h, Vector2(126, 94), Vector2(210, 12), 0.55, teal)
	_l(h, "+12% урона · −5% КД · +25 HP", Vector2(126, 116), Vector2(220, 18), 11, Color(0.72, 0.80, 0.80))
	_l(h, "Нажми C — персонаж", Vector2(126, 150), Vector2(220, 16), 10, Color(0.50, 0.58, 0.60))

	# Крупные карточки способностей
	var keys := ["Q", "W", "E", "R"]
	var titles := ["Насмешка", "Щит", "Рывок", "Удар"]
	var cols := [Color(0.95, 0.62, 0.30), Color(0.35, 0.75, 0.95), Color(0.55, 0.48, 0.98), Color(0.95, 0.42, 0.36)]
	for i in 4:
		var r := Rect2(402 + i * 124, 542, 112, 150)
		var p := _p(r, Color(0.04, 0.07, 0.09, 0.95), cols[i], 12, 2)
		_icon(p, "res://assets/ui/icons/kenta_%s.png" % ["q", "w", "e", "r"][i], Vector2(12, 10), Vector2(88, 76))
		_l(p, titles[i], Vector2(8, 88), Vector2(96, 18), 12, Color(0.94, 0.94, 0.90), HORIZONTAL_ALIGNMENT_CENTER)
		_l(p, keys[i], Vector2(8, 108), Vector2(96, 20), 15, cols[i], HORIZONTAL_ALIGNMENT_CENTER)
		_l(p, "готово" if i < 3 else "6с", Vector2(8, 132), Vector2(96, 12), 8, Color(0.65, 0.70, 0.72), HORIZONTAL_ALIGNMENT_CENTER)

	# Квесты-карточки
	for i in 3:
		var q := _p(Rect2(986, 96 + i * 84, 276, 72), panel, teal if i == 0 else edge, 10, 2 if i == 0 else 1)
		_l(q, ["◆ Затонувшие катакомбы", "! Награда к сдаче", "+ Побочная цель"][i],
			Vector2(12, 8), Vector2(250, 18), 13, [teal, gold, Color(0.55, 0.85, 0.52)][i])
		_l(q, ["Убито нежити 12 / 20", "Главный квест главы", "Спасти трёх жителей"][i],
			Vector2(12, 30), Vector2(250, 16), 11, Color(0.72, 0.78, 0.80))
		if i == 0:
			_bar(q, Vector2(12, 54), Vector2(250, 6), 0.6, teal)

	# Миникарта-круг
	var m := _p(Rect2(1082, 500, 180, 180), Color(0.025, 0.055, 0.065, 0.94), teal, 90, 2)
	_node_dot(m, Vector2(58, 68), Color(0.95, 0.35, 0.30))
	_node_dot(m, Vector2(112, 54), Color(0.95, 0.35, 0.30))
	_node_dot(m, Vector2(124, 112), Color(0.55, 0.85, 0.52))
	_node_dot(m, Vector2(76, 124), teal, 7.0)
	_l(m, "КЭНТА", Vector2(52, 140), Vector2(76, 16), 10, teal, HORIZONTAL_ALIGNMENT_CENTER)

	_l(self, "Угли: 7 240", Vector2(1040, 22), Vector2(210, 24), 15, gold, HORIZONTAL_ALIGNMENT_RIGHT)


# --- A+B. dark base + Wayfinder cards ---------------------------------------

func _mix() -> void:
	var gold := Color(0.88, 0.72, 0.42)
	var teal := Color(0.30, 0.80, 0.78)
	var violet := Color(0.62, 0.48, 0.98)
	var panel := Color(0.022, 0.031, 0.042, 0.94)
	var edge := Color(0.34, 0.43, 0.50, 0.60)

	# Герой: спокойная тёмная панель A.
	var h := _p(Rect2(18, 18, 344, 138), panel, edge, 10)
	_icon(h, "res://assets/ui/portraits/kenta.svg", Vector2(14, 14), Vector2(92, 112))
	_l(h, "КЭНТА", Vector2(120, 14), Vector2(200, 26), 22, gold)
	_l(h, "Школа Волка · ур. 7", Vector2(120, 40), Vector2(210, 18), 12, Color(0.64, 0.70, 0.74))
	_bar(h, Vector2(120, 66), Vector2(208, 15), 0.78, Color(0.80, 0.29, 0.25))
	_bar(h, Vector2(120, 86), Vector2(208, 11), 0.55, teal)
	_l(h, "Кунай-метка · +9% урона", Vector2(120, 106), Vector2(214, 16), 10, Color(0.55, 0.62, 0.66))

	# Цель этапа сверху.
	var obj := _p(Rect2(392, 18, 470, 54), panel, edge, 8)
	_l(obj, "ЭТАП 2 / 4 · ЭЛИТА", Vector2(14, 6), Vector2(220, 16), 10, Color(0.55, 0.62, 0.68))
	_l(obj, "Убить вампира и его свиту", Vector2(14, 24), Vector2(320, 22), 16, Color(0.93, 0.91, 0.84))
	_l(obj, "12:48", Vector2(380, 12), Vector2(76, 30), 24, gold, HORIZONTAL_ALIGNMENT_RIGHT)

	# Квесты: карточки B, но в тёмной палитре A.
	var qcols := [teal, gold, Color(0.52, 0.84, 0.50)]
	var qtext := ["◆ Затонувшие катакомбы", "! Награда к сдаче", "+ Побочная цель"]
	for i in 3:
		var q := _p(Rect2(946, 18 + i * 82, 316, 70), panel, edge, 8)
		var strip := ColorRect.new()
		strip.position = Vector2(0, 0)
		strip.size = Vector2(4, 70)
		strip.color = qcols[i]
		q.add_child(strip)
		_l(q, qtext[i], Vector2(14, 8), Vector2(288, 18), 13, qcols[i])
		_l(q, ["Убито нежити 12 / 20", "Главный квест главы", "Спасти трёх жителей"][i],
			Vector2(14, 30), Vector2(288, 16), 11, Color(0.72, 0.78, 0.80))
		if i == 0:
			_bar(q, Vector2(14, 54), Vector2(284, 6), 0.6, teal)

	# Карточки способностей B на тёмной базе A.
	var keys := ["Q", "W", "E", "R"]
	var titles := ["Метка", "Шаг", "Веер", "Танец"]
	var cols := [gold, violet, teal, Color(0.92, 0.46, 0.34)]
	for i in 4:
		var p := _p(Rect2(402 + i * 116, 558, 108, 126), Color(0.025, 0.034, 0.046, 0.96), cols[i], 9, 2)
		var top := ColorRect.new()
		top.position = Vector2(0, 0)
		top.size = Vector2(108, 3)
		top.color = cols[i]
		p.add_child(top)
		_icon(p, "res://assets/ui/icons/kenta_%s.png" % ["q", "w", "e", "r"][i], Vector2(10, 10), Vector2(88, 66))
		_l(p, titles[i], Vector2(6, 82), Vector2(96, 18), 12, Color(0.94, 0.94, 0.90), HORIZONTAL_ALIGNMENT_CENTER)
		_l(p, keys[i], Vector2(6, 100), Vector2(96, 18), 14, cols[i], HORIZONTAL_ALIGNMENT_CENTER)
		_l(p, "готово" if i < 3 else "6с", Vector2(6, 118), Vector2(96, 10), 8,
			Color(0.65, 0.70, 0.72), HORIZONTAL_ALIGNMENT_CENTER)

	# Миникарта-круг, но в графите.
	var m := _p(Rect2(1080, 512, 180, 180), Color(0.020, 0.030, 0.040, 0.95), edge, 90, 2)
	_node_dot(m, Vector2(58, 64), Color(0.90, 0.35, 0.30))
	_node_dot(m, Vector2(112, 50), Color(0.90, 0.35, 0.30))
	_node_dot(m, Vector2(126, 108), Color(0.55, 0.85, 0.52))
	_node_dot(m, Vector2(76, 124), teal, 7.0)
	_l(m, "КЭНТА", Vector2(52, 142), Vector2(76, 14), 9, teal, HORIZONTAL_ALIGNMENT_CENTER)

	_l(self, "I — сумка · C — персонаж · M — карта", Vector2(22, 668), Vector2(420, 16), 10,
		Color(0.46, 0.52, 0.56))


# --- C. dense MOBA ----------------------------------------------------------

func _moba() -> void:
	var steel := Color(0.030, 0.055, 0.085, 0.95)
	var edge := Color(0.25, 0.45, 0.62, 0.75)
	var blue := Color(0.35, 0.68, 0.95)
	var gold := Color(0.90, 0.74, 0.38)

	# Верхняя панель команд
	var top := _p(Rect2(0, 0, 1280, 62), steel, edge, 0)
	for i in 5:
		var x := 10 + i * 66
		var p := _p(Rect2(x, 8, 58, 46), Color(0.06, 0.10, 0.14, 0.95), blue if i < 3 else edge, 6)
		_l(p, ["A", "K", "R", "M", "T"][i], Vector2(0, 12), Vector2(58, 20), 14, Color(0.8, 0.85, 0.9), HORIZONTAL_ALIGNMENT_CENTER)
		_bar(p, Vector2(4, 36), Vector2(50, 5), [0.9, 0.7, 0.5, 0.8, 0.3][i], Color(0.35, 0.75, 0.45))
	_l(top, "12:48", Vector2(540, 10), Vector2(200, 36), 27, Color(0.94, 0.92, 0.84), HORIZONTAL_ALIGNMENT_CENTER)
	_l(top, "СЧЁТ 14 : 9", Vector2(540, 40), Vector2(200, 14), 10, Color(0.62, 0.68, 0.70), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 5:
		var x := 1010 + i * 50
		var p := _p(Rect2(x, 10, 44, 42), Color(0.10, 0.05, 0.05, 0.95), Color(0.65, 0.28, 0.24), 6)
		_l(p, ["V", "G", "S", "W", "P"][i], Vector2(0, 10), Vector2(44, 18), 12, Color(0.9, 0.75, 0.72), HORIZONTAL_ALIGNMENT_CENTER)

	# Левая лента событий
	var feed := _p(Rect2(18, 78, 300, 132), steel, edge, 6)
	_l(feed, "БОЙ", Vector2(10, 6), Vector2(100, 14), 9, Color(0.50, 0.58, 0.64))
	var events := ["Кэнта убил скелета", "Элита: вампир", "Сундук открыт", "Рин +250 HP"]
	for i in 4:
		_l(feed, events[i], Vector2(10, 24 + i * 24), Vector2(280, 18), 11,
			Color(0.86, 0.84, 0.76) if i < 2 else Color(0.55, 0.62, 0.64))

	# Правая статистика/баффы
	var stats := _p(Rect2(972, 78, 290, 150), steel, edge, 6)
	_l(stats, "ГЕРОЙ · КЭНТА", Vector2(10, 6), Vector2(260, 16), 10, Color(0.58, 0.66, 0.70))
	_l(stats, "Урон 62 · HP 492 · КД ×0.95", Vector2(10, 26), Vector2(270, 20), 13, Color(0.90, 0.90, 0.84))
	for i in 4:
		var b := _p_in(stats, Rect2(10 + i * 40, 56, 32, 32), Color(0.04, 0.08, 0.11, 0.96), blue, 5)
		_l(b, ["⚔", "◆", "✦", "▲"][i], Vector2(0, 6), Vector2(32, 20), 14, blue, HORIZONTAL_ALIGNMENT_CENTER)
	_l(stats, "Баффы: ярость 6 c · щит 40 · метка", Vector2(10, 96), Vector2(260, 18), 10, Color(0.66, 0.72, 0.74))
	_l(stats, "Задание: убить 20 нежити  12 / 20", Vector2(10, 118), Vector2(260, 18), 10, gold)

	# Нижняя панель
	var low := _p(Rect2(330, 592, 620, 108), steel, edge, 8)
	_l(low, "КЭНТА  ·  ур. 7", Vector2(14, 8), Vector2(200, 18), 13, gold)
	_bar(low, Vector2(14, 30), Vector2(220, 13), 0.78, Color(0.82, 0.30, 0.26))
	_bar(low, Vector2(14, 47), Vector2(220, 9), 0.55, blue)
	_l(low, "384/492", Vector2(150, 30), Vector2(86, 14), 9, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT)
	_l(low, "Q", Vector2(250, 20), Vector2(60, 18), 12, Color(0.55, 0.62, 0.66), HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		_slot(low, Rect2(250 + i * 84, 40, 76, 58), ["Насмешка", "Щит", "Рывок", "Удар"][i],
			"res://assets/ui/icons/kenta_%s.png" % ["q", "w", "e", "r"][i], gold if i < 3 else Color(0.85, 0.5, 0.25), ["Q", "W", "E", "R"][i])

	# Миникарта
	var m := _p(Rect2(1082, 536, 180, 164), steel, edge, 6)
	_l(m, "МИНИКАРТА", Vector2(8, 4), Vector2(100, 14), 9, Color(0.52, 0.58, 0.62))
	_node_dot(m, Vector2(42, 54), Color(0.90, 0.35, 0.30))
	_node_dot(m, Vector2(96, 44), Color(0.90, 0.35, 0.30))
	_node_dot(m, Vector2(132, 92), Color(0.50, 0.82, 0.50))
	_node_dot(m, Vector2(66, 116), blue, 7.0)
	_l(m, "Руины · 7 узлов", Vector2(8, 138), Vector2(160, 14), 9, Color(0.56, 0.66, 0.72))
