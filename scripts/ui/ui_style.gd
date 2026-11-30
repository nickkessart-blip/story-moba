class_name UiStyle
extends RefCounted
## Минималистичный тёмный UI: графитовые панели, тонкая холодная рамка,
## редкие тёплые акценты и циан для маны/магии.
##
## Тяжёлые фактурные PNG (камень, золото, баннер) остаются в assets/ui/,
## но в рантайме используются сдержанно: тёмная плита, полосы и пергамент
## только в диалоге. Основа — StyleBoxFlat и лёгкая текстура panel_dark.
## Все StyleBox/Texture кэшируются, новых ресурсов каждый кадр нет.

const UI_DIR := "res://assets/ui/"

const TEX_DARK := "panel_dark.png"
const TEX_PARCHMENT := "panel_parchment.png"
const TEX_BAR_BG := "bar_bg.png"
const TEX_BAR_FILL := "bar_fill.png"
const TEX_GRABBER := "slider_grabber.png"
# Тяжёлые варианты (panel_stone, border_gold, button_*, slot, minimap_frame,
# banner) остаются в assets/ui/ как исходники, но в минималистичном UI
# намеренно не используются.

const GOLD := Color(0.86, 0.71, 0.40)
const GOLD_BRIGHT := Color(0.98, 0.84, 0.56)
const GOLD_DARK := Color(0.48, 0.37, 0.18)
const CYAN := Color(0.42, 0.78, 0.82)
const WARM_WHITE := Color(0.88, 0.91, 0.92)
const COOL_GRAY := Color(0.58, 0.66, 0.72)
const MUTED := Color(0.40, 0.47, 0.53)
const INK := Color(0.15, 0.12, 0.09)
const INK_SOFT := Color(0.30, 0.25, 0.19)
const DANGER := Color(0.82, 0.32, 0.28)

const HP := Color(0.76, 0.28, 0.24)
const MANA := Color(0.35, 0.69, 0.86)
const XP := Color(0.80, 0.67, 0.36)
const BOSS := Color(0.86, 0.54, 0.24)

const PANEL_BG := Color(0.028, 0.036, 0.044, 0.95)
const BORDER := Color(0.30, 0.39, 0.45, 0.60)
const BORDER_BRIGHT := Color(0.48, 0.58, 0.65, 0.88)

static var _textures: Dictionary = {}
static var _styles: Dictionary = {}


# --- Текстуры ---------------------------------------------------------------

static func texture(file_name: String) -> Texture2D:
	if _textures.has(file_name):
		return _textures[file_name] as Texture2D
	var path := UI_DIR + file_name
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res = load(path)
		if res is Texture2D:
			tex = res
	if tex == null and FileAccess.file_exists(path):
		var img := Image.new()
		if img.load(path) == OK:
			tex = ImageTexture.create_from_image(img)
	_textures[file_name] = tex
	return tex


## Системные иконки Kenney (CC0), выкрашенные в белый и тонируемые через modulate.
## Файлы лежат в assets/ui/kenney; путь кэшируется вместе с остальными текстурами.
static func icon(file_name: String) -> Texture2D:
	return texture("kenney/" + file_name)


static func title_font_size() -> int:
	return 30


static func gold_line(alpha := 0.30) -> Color:
	return Color(GOLD.r, GOLD.g, GOLD.b, alpha)


static func cyan_line(alpha := 0.30) -> Color:
	return Color(CYAN.r, CYAN.g, CYAN.b, alpha)


static func text_color(role := "body") -> Color:
	match role:
		"title", "gold":
			return GOLD
		"cyan", "mana":
			return CYAN
		"cool", "caption":
			return COOL_GRAY
		"muted", "hint":
			return MUTED
		"ink":
			return INK
		"ink_soft":
			return INK_SOFT
		"danger":
			return DANGER
		_:
			return WARM_WHITE


# --- Фабрики ----------------------------------------------------------------

static func _flat(
	key: String,
	bg: Color,
	border: Color,
	content: Vector2,
	radius := 5,
	border_width := 1,
	shadow := 0,
	shadow_color := Color(0.0, 0.0, 0.0, 0.30)
) -> StyleBoxFlat:
	if _styles.has(key):
		return _styles[key] as StyleBoxFlat
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = content.x
	sb.content_margin_right = content.x
	sb.content_margin_top = content.y
	sb.content_margin_bottom = content.y
	if shadow > 0:
		sb.shadow_color = shadow_color
		sb.shadow_size = shadow
	_styles[key] = sb
	return sb


static func _tex_style(
	file_name: String,
	margins: Vector4,
	content: Vector2,
	tint: Color
) -> StyleBoxTexture:
	var tex := texture(file_name)
	if tex == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.texture_margin_left = margins.x
	sb.texture_margin_top = margins.y
	sb.texture_margin_right = margins.z
	sb.texture_margin_bottom = margins.w
	sb.content_margin_left = content.x
	sb.content_margin_right = content.x
	sb.content_margin_top = content.y
	sb.content_margin_bottom = content.y
	sb.modulate_color = tint
	# Края тянем: 9-slice не даёт шва, а фактура остаётся спокойной.
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	return sb


# --- Панели -----------------------------------------------------------------

static func panel(kind := "stone") -> StyleBox:
	var key := "panel:" + kind
	if _styles.has(key):
		return _styles[key] as StyleBox

	var content := Vector2(24.0, 22.0)
	var tint := Color(0.62, 0.70, 0.76, 0.96)
	var bg := PANEL_BG
	var border := BORDER
	var radius := 6
	var shadow := 10
	var use_parchment := false
	var flat_only := false

	match kind:
		"parchment", "tooltip":
			use_parchment = true
			content = Vector2(22.0, 20.0)
			tint = Color(0.84, 0.81, 0.74, 0.98)
		"menu":
			tint = Color(0.55, 0.63, 0.70, 0.86)
			content = Vector2(24.0, 22.0)
			bg = Color(0.020, 0.028, 0.035, 0.80)
			border = Color(0.28, 0.36, 0.42, 0.45)
			shadow = 16
		"hud":
			tint = Color(0.56, 0.64, 0.70, 0.86)
			content = Vector2(12.0, 10.0)
			bg = Color(0.025, 0.033, 0.040, 0.84)
			radius = 4
			shadow = 6
		"plaque":
			tint = Color(0.54, 0.62, 0.68, 0.86)
			content = Vector2(10.0, 8.0)
			bg = Color(0.025, 0.033, 0.040, 0.84)
			radius = 4
			shadow = 6
		"plaque_boss", "boss":
			tint = Color(0.95, 0.66, 0.58, 0.92)
			content = Vector2(10.0, 8.0)
			bg = Color(0.055, 0.032, 0.028, 0.88)
			border = Color(0.62, 0.30, 0.24, 0.65)
			radius = 4
			shadow = 6
		"summary":
			tint = Color(0.72, 0.80, 0.86, 0.98)
			content = Vector2(24.0, 22.0)
			bg = Color(0.028, 0.036, 0.044, 0.98)
			border = Color(0.38, 0.48, 0.54, 0.65)
			shadow = 18
		"card":
			tint = Color(0.62, 0.72, 0.80, 0.94)
			content = Vector2(16.0, 14.0)
			bg = Color(0.034, 0.043, 0.052, 0.94)
			border = Color(0.28, 0.36, 0.42, 0.42)
			shadow = 0
		"card_hover":
			tint = Color(0.84, 0.96, 1.0, 0.97)
			content = Vector2(16.0, 14.0)
			bg = Color(0.060, 0.076, 0.090, 0.97)
			border = BORDER_BRIGHT
			shadow = 6
		"card_selected":
			tint = Color(1.0, 0.86, 0.58, 0.99)
			content = Vector2(16.0, 14.0)
			bg = Color(0.075, 0.066, 0.046, 0.97)
			border = GOLD
			shadow = 4
		"card_selected_hover":
			tint = Color(1.0, 0.92, 0.68, 1.0)
			content = Vector2(16.0, 14.0)
			bg = Color(0.090, 0.080, 0.056, 0.98)
			border = GOLD_BRIGHT
			shadow = 6
		"portrait":
			tint = Color(1.0, 0.88, 0.64, 0.98)
			content = Vector2(4.0, 4.0)
			bg = Color(0.020, 0.028, 0.035, 0.98)
			border = Color(0.72, 0.60, 0.35, 0.70)
			shadow = 0
		"banner":
			flat_only = true
			content = Vector2(16.0, 8.0)
			bg = Color(0.030, 0.038, 0.046, 0.92)
			radius = 4
			shadow = 0
		"minimap":
			flat_only = true
			content = Vector2(0.0, 0.0)
			bg = Color(0.0, 0.0, 0.0, 0.0)
			border = Color(0.34, 0.43, 0.49, 0.70)
			radius = 4
			shadow = 0
		"debug":
			tint = Color(0.50, 0.58, 0.63, 0.90)
			content = Vector2(8.0, 6.0)
			bg = Color(0.018, 0.024, 0.030, 0.92)
			border = Color(0.28, 0.36, 0.42, 0.55)
			radius = 4
			shadow = 4
		_:
			pass

	if use_parchment:
		var sb_p: StyleBox = _tex_style(TEX_PARCHMENT, Vector4(24, 24, 24, 24),
			content, tint)
		if sb_p != null:
			_styles[key] = sb_p
			return sb_p
		var fb_p := _flat(key + ":fallback", Color(0.58, 0.52, 0.42, 0.98),
			Color(0.30, 0.26, 0.20, 0.90), content, 4, 1, 8)
		_styles[key] = fb_p
		return fb_p

	if not flat_only:
		var sb_t: StyleBox = _tex_style(TEX_DARK, Vector4(6, 6, 6, 6),
			content, tint)
		if sb_t != null:
			_styles[key] = sb_t
			return sb_t

	var fb := _flat(key, bg, border, content, radius, 1, shadow,
		Color(0.0, 0.0, 0.0, 0.38))
	return fb


# --- Кнопки -----------------------------------------------------------------

static func button(state := "normal", primary := false) -> StyleBox:
	var key := "button:%s:%s" % [state, primary]
	if _styles.has(key):
		return _styles[key] as StyleBox
	var bg := Color(0.045, 0.058, 0.070, 0.94)
	var border := Color(0.28, 0.36, 0.42, 0.62)
	var shadow := 2
	var shadow_color := Color(0.0, 0.0, 0.0, 0.28)
	var radius := 5
	match state:
		"hover", "focus":
			bg = Color(0.072, 0.094, 0.112, 0.97)
			border = Color(0.50, 0.62, 0.70, 0.88)
			shadow = 6
			shadow_color = Color(0.30, 0.55, 0.65, 0.16)
		"pressed":
			bg = Color(0.030, 0.040, 0.050, 0.98)
			border = Color(0.60, 0.48, 0.26, 0.85)
			shadow = 0
		"disabled":
			bg = Color(0.024, 0.031, 0.038, 0.70)
			border = Color(0.18, 0.23, 0.28, 0.45)
			shadow = 0
	if primary:
		radius = 5
		if state == "disabled":
			pass
		elif state == "hover" or state == "focus":
			bg = Color(0.085, 0.076, 0.052, 0.98)
			border = GOLD_BRIGHT
			shadow = 6
			shadow_color = Color(0.86, 0.71, 0.40, 0.15)
		elif state == "pressed":
			bg = Color(0.045, 0.040, 0.030, 0.98)
			border = GOLD_DARK
			shadow = 0
		else:
			bg = Color(0.060, 0.055, 0.042, 0.96)
			border = Color(GOLD.r, GOLD.g, GOLD.b, 0.80)
			shadow = 2
			shadow_color = Color(0.0, 0.0, 0.0, 0.30)
	return _flat(key, bg, border, Vector2(18.0, 7.0), radius, 1, shadow, shadow_color)


static func button_tint(state: String, tint: Color) -> StyleBox:
	var key := "button_tint:%s:%s" % [state, tint.to_html()]
	if _styles.has(key):
		return _styles[key] as StyleBox
	var bg := Color(0.032, 0.040, 0.048, 0.94).lerp(tint, 0.10)
	var border := Color(tint.r, tint.g, tint.b, 0.55)
	var shadow := 0
	var shadow_color := Color(0.0, 0.0, 0.0, 0.0)
	if state == "hover" or state == "focus":
		bg = Color(0.050, 0.062, 0.074, 0.97).lerp(tint, 0.12)
		border = Color(tint.r, tint.g, tint.b, 0.90)
		shadow = 6
		shadow_color = Color(tint.r, tint.g, tint.b, 0.14)
	elif state == "pressed":
		bg = Color(0.022, 0.029, 0.036, 0.98).lerp(tint, 0.08)
		border = Color(tint.r, tint.g, tint.b, 0.75)
	return _flat(key, bg, border, Vector2(14.0, 7.0), 5, 1, shadow, shadow_color)


static func apply_button(b: Button, primary := false) -> void:
	if b == null:
		return
	b.add_theme_stylebox_override("normal", button("normal", primary))
	b.add_theme_stylebox_override("hover", button("hover", primary))
	b.add_theme_stylebox_override("pressed", button("pressed", primary))
	b.add_theme_stylebox_override("focus", button("hover", primary))
	b.add_theme_stylebox_override("disabled", button("disabled", primary))
	b.add_theme_color_override("font_color", WARM_WHITE)
	b.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_focus_color", GOLD_BRIGHT)
	b.add_theme_color_override("font_pressed_color", GOLD)
	b.add_theme_color_override("font_disabled_color", MUTED)
	b.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.50))
	b.add_theme_constant_override("shadow_offset_x", 1)
	b.add_theme_constant_override("shadow_offset_y", 1)


static func apply_option(opt: OptionButton) -> void:
	if opt == null:
		return
	apply_button(opt)
	var popup := opt.get_popup()
	if popup != null:
		popup.add_theme_stylebox_override("panel",
			_flat("popup_panel", Color(0.024, 0.031, 0.039, 0.98),
				BORDER, Vector2(10.0, 8.0), 4, 1, 12))
		popup.add_theme_color_override("font_color", WARM_WHITE)
		popup.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
		popup.add_theme_color_override("font_disabled_color", MUTED)
		popup.add_theme_color_override("font_separator_color", BORDER)
		popup.add_theme_color_override("font_accelerator_color", COOL_GRAY)
		popup.add_theme_constant_override("v_separation", 6)


static func apply_check(c: CheckButton) -> void:
	if c == null:
		return
	c.add_theme_color_override("font_color", WARM_WHITE)
	c.add_theme_color_override("font_hover_color", GOLD_BRIGHT)
	c.add_theme_color_override("font_pressed_color", GOLD)
	c.add_theme_color_override("font_hover_pressed_color", GOLD_BRIGHT)
	c.add_theme_color_override("font_disabled_color", MUTED)
	c.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.50))
	c.add_theme_constant_override("shadow_offset_x", 1)
	c.add_theme_constant_override("shadow_offset_y", 1)


static func apply_slider(slider: HSlider) -> void:
	if slider == null:
		return
	var track := _flat("slider_track", Color(0.025, 0.033, 0.040, 0.96),
		Color(0.28, 0.36, 0.42, 0.60), Vector2(0.0, 3.0), 3, 1, 0)
	var fill := _flat("slider_fill", Color(0.45, 0.62, 0.68, 0.85),
		Color(0.58, 0.72, 0.78, 0.90), Vector2(0.0, 2.0), 3, 1, 0)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	var grabber := texture(TEX_GRABBER)
	if grabber != null:
		slider.add_theme_icon_override("grabber", grabber)
		slider.add_theme_icon_override("grabber_highlight", grabber)
		slider.add_theme_icon_override("grabber_disabled", grabber)


# --- Слоты и карточки -------------------------------------------------------

static func slot() -> StyleBox:
	return _flat("slot", Color(0.030, 0.038, 0.046, 0.92),
		Color(0.28, 0.36, 0.42, 0.58), Vector2(4.0, 4.0), 6, 1, 2,
		Color(0.0, 0.0, 0.0, 0.30))


static func slot_tint(tint: Color) -> StyleBox:
	var key := "slot:" + tint.to_html()
	if _styles.has(key):
		return _styles[key] as StyleBox
	var bg := Color(0.030, 0.038, 0.046, 0.92).lerp(tint, 0.10)
	var border := Color(tint.r, tint.g, tint.b, 0.60)
	return _flat(key, bg, border, Vector2(4.0, 4.0), 6, 1, 2,
		Color(0.0, 0.0, 0.0, 0.30))


static func node_slot(accent: Color, done: bool, can: bool, hover := false) -> StyleBox:
	var key := "node:%s:%s:%s:%s" % [accent.to_html(), done, can, hover]
	if _styles.has(key):
		return _styles[key] as StyleBox
	var bg := Color(0.030, 0.038, 0.046, 0.90)
	var border := Color(0.28, 0.36, 0.42, 0.45)
	if done:
		bg = bg.lerp(accent, 0.08)
		border = Color(accent.r, accent.g, accent.b, 0.90)
	elif can:
		bg = bg.lerp(accent, 0.10 if hover else 0.05)
		border = Color(accent.r, accent.g, accent.b, 0.90 if hover else 0.60)
	var shadow := 6 if hover and can else 0
	var shadow_color := Color(accent.r, accent.g, accent.b, 0.12) if shadow > 0 else Color(0, 0, 0, 0)
	return _flat(key, bg, border, Vector2(10.0, 5.0), 6, 1, shadow, shadow_color)


static func relic_card(accent: Color, hover: bool) -> StyleBox:
	var key := "relic:%s:%s" % [accent.to_html(), hover]
	if _styles.has(key):
		return _styles[key] as StyleBox
	var bg := Color(0.034, 0.043, 0.052, 0.94)
	var border := Color(accent.r, accent.g, accent.b, 0.45)
	if hover:
		bg = Color(0.055, 0.068, 0.078, 0.97)
		border = Color(accent.r, accent.g, accent.b, 0.90)
	return _flat(key, bg, border, Vector2(16.0, 14.0), 6, 1,
		6 if hover else 0,
		Color(accent.r, accent.g, accent.b, 0.12) if hover else Color(0, 0, 0, 0))


static func skin_button(color: Color, equipped: bool, unlocked: bool, state := "normal") -> StyleBox:
	var key := "skin:%s:%s:%s:%s" % [color.to_html(), equipped, unlocked, state]
	if _styles.has(key):
		return _styles[key] as StyleBox
	var bg := Color(0.034, 0.043, 0.052, 0.94)
	var border := Color(color.r, color.g, color.b, 0.55)
	if equipped:
		bg = Color(0.060, 0.055, 0.040, 0.96)
		border = Color(GOLD.r, GOLD.g, GOLD.b, 0.90)
	elif not unlocked:
		bg = Color(0.024, 0.031, 0.038, 0.82)
		border = Color(MUTED.r, MUTED.g, MUTED.b, 0.45)
	var is_hover := state == "hover" or state == "focus"
	if is_hover:
		bg = bg.lightened(0.05) if equipped else bg.lerp(color, 0.06)
		border = Color(border.r, border.g, border.b, 0.95)
	elif state == "pressed":
		bg = bg.darkened(0.06)
		border = Color(border.r, border.g, border.b, 0.75)
	return _flat(key, bg, border, Vector2(14.0, 7.0), 5, 1,
		5 if is_hover else 0,
		Color(color.r, color.g, color.b, 0.10))


# --- Полосы и рамки ---------------------------------------------------------

static func bar_bg() -> StyleBox:
	if _styles.has("bar_bg"):
		return _styles["bar_bg"] as StyleBox
	var sb: StyleBox = _tex_style(TEX_BAR_BG, Vector4(4, 2, 4, 2),
		Vector2(0.0, 0.0), Color(0.58, 0.67, 0.73, 0.95))
	if sb == null:
		sb = _flat("bar_bg", Color(0.012, 0.02, 0.03, 0.94),
			Color(0.30, 0.39, 0.45, 0.45), Vector2(0.0, 0.0), 3, 1, 0)
	else:
		_styles["bar_bg"] = sb
	return sb as StyleBox


static func bar_fill(tint := Color.WHITE) -> StyleBox:
	var key := "bar_fill:" + tint.to_html()
	if _styles.has(key):
		return _styles[key] as StyleBox
	var sb: StyleBox = _tex_style(TEX_BAR_FILL, Vector4(4, 2, 4, 2),
		Vector2(0.0, 0.0), tint)
	if sb == null:
		sb = _flat(key, tint, tint.lightened(0.30), Vector2(0.0, 0.0), 3, 1, 0)
	else:
		_styles[key] = sb
	return sb as StyleBox


static func apply_bar(bar: ProgressBar, tint: Color) -> void:
	if bar == null:
		return
	bar.add_theme_stylebox_override("background", bar_bg())
	bar.add_theme_stylebox_override("fill", bar_fill(tint))


static func frame() -> StyleBox:
	return _flat("frame", Color(0.0, 0.0, 0.0, 0.0), GOLD,
		Vector2(4.0, 4.0), 6, 1, 0)


static func minimap_frame() -> StyleBox:
	return panel("minimap")


static func banner() -> StyleBox:
	return panel("banner")


# --- Применение к узлам -----------------------------------------------------

static func apply_panel(p: Panel, kind := "stone") -> void:
	if p != null:
		p.add_theme_stylebox_override("panel", panel(kind))


static func apply_container(p: PanelContainer, kind := "stone") -> void:
	if p != null:
		p.add_theme_stylebox_override("panel", panel(kind))


static func apply_label(l: Label, role := "body") -> void:
	if l == null:
		return
	l.add_theme_color_override("font_color", text_color(role))
	if role == "ink" or role == "ink_soft":
		l.add_theme_color_override("font_shadow_color", Color(1.0, 0.96, 0.84, 0.16))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)
	else:
		l.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.58))
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 1)


## Холодный разделитель; тёплый/золотой оставлен только акцентам.
static func apply_rule(rect: ColorRect, alpha := 0.30) -> void:
	if rect != null:
		rect.color = Color(BORDER.r, BORDER.g, BORDER.b, alpha)


static var _paint_mat: ShaderMaterial


## Мягкий cel-фильтр для фоновых key art (не для текста/иконок).
static func paint_material() -> ShaderMaterial:
	if _paint_mat == null:
		_paint_mat = ShaderMaterial.new()
		_paint_mat.shader = preload("res://assets/shaders/ui_paint.gdshader")
	return _paint_mat
