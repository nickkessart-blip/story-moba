class_name EnvKit
extends RefCounted
## Процедурное окружение арены и хаба: небо, туман, камень, факелы, руны, пропы.
## Всё генерируется кодом и кэшируется: внешних ассетов нет, бюджет GT 620M.
## Правила: один DirectionalLight3D без теней, максимум 2 OmniLight3D на сцену,
## повторяющиеся пропы — MultiMesh, свечение — emissive/unshaded, без glow/SSAO.
## Материалы окружения — Cel.material (unshaded toon); туман профиля задаётся вручную.

const ARENA_SEED := 20261126

## Handpainted-текстуры окружения. kind в Cel.material знает только stone/paint,
## поэтому _cel подменяет albedo_tex на свою копию материала (кэш Cel не мутируем).
const TEX_PATHS := {
	"wood": "res://assets/textures/cel_wood.png",
	"bark": "res://assets/textures/cel_bark.png",
	"cloth": "res://assets/textures/cel_cloth.png",
	"metal": "res://assets/textures/cel_metal.png",
	"leather": "res://assets/textures/cel_leather.png",
	"rune": "res://assets/textures/cel_rune.png",
}

## Пруды: маленькие, у края площадки, вне дорожек и боевых проходов.
const PONDS := {
	"arena": {
		"pos": Vector3(4.2, 0.015, 10.1), "radius": 1.45,
		"tint": Color(0.28, 0.64, 0.70),
	},
	"camp": {
		"pos": Vector3(7.6, 0.015, 8.9), "radius": 1.75,
		"tint": Color(0.32, 0.70, 0.58),
	},
	"ruins": {
		"pos": Vector3(-7.8, 0.015, 6.8), "radius": 1.65,
		"tint": Color(0.44, 0.58, 0.88),
	},
}

const PROFILES := {
	"arena": {
		"sky_top": Color(0.025, 0.045, 0.085),
		"sky_horizon": Color(0.36, 0.26, 0.22),
		"sky_curve": 0.12,
		"ground_horizon": Color(0.13, 0.15, 0.17),
		"ground_bottom": Color(0.012, 0.018, 0.026),
		"sun_color": Color(1.0, 0.72, 0.44),
		"sun_energy": 0.95,
		"ambient_color": Color(0.30, 0.44, 0.56),
		"ambient_energy": 0.80,
		"fog_color": Color(0.14, 0.18, 0.22),
		"fog_density": 0.019,
		"fill_color": Color(0.40, 0.60, 0.88),
		"fill_energy": 0.40,
		"fire": Color(1.0, 0.56, 0.20),
		"rune": Color(0.30, 0.82, 0.78),
		"accent": Color(0.68, 0.15, 0.19),
		"warm_light_pos": Vector3(0.0, 1.4, 0.0),
		"warm_light_color": Color(1.0, 0.66, 0.34),
		"warm_light_range": 14.0,
		"warm_light_energy": 0.0,
		"ground_ramp": [
			Color(0.060, 0.095, 0.090), Color(0.085, 0.135, 0.115),
			Color(0.120, 0.170, 0.140), Color(0.165, 0.205, 0.175),
			Color(0.225, 0.250, 0.215),
		],
		"wall_ramp": [
			Color(0.075, 0.095, 0.105), Color(0.125, 0.150, 0.155),
			Color(0.180, 0.195, 0.190), Color(0.245, 0.245, 0.225),
			Color(0.320, 0.305, 0.265),
		],
		"plaza_ramp": [
			Color(0.14, 0.18, 0.17), Color(0.22, 0.26, 0.24),
			Color(0.30, 0.33, 0.30), Color(0.38, 0.39, 0.35),
			Color(0.46, 0.45, 0.40),
		],
	},
	"camp": {
		"sky_top": Color(0.022, 0.040, 0.075),
		"sky_horizon": Color(0.40, 0.27, 0.20),
		"sky_curve": 0.13,
		"ground_horizon": Color(0.14, 0.15, 0.16),
		"ground_bottom": Color(0.012, 0.018, 0.024),
		"sun_color": Color(1.0, 0.70, 0.42),
		"sun_energy": 0.85,
		"ambient_color": Color(0.26, 0.36, 0.50),
		"ambient_energy": 0.75,
		"fog_color": Color(0.13, 0.17, 0.21),
		"fog_density": 0.019,
		"fill_color": Color(0.38, 0.56, 0.84),
		"fill_energy": 0.38,
		"fire": Color(1.0, 0.58, 0.22),
		"rune": Color(0.36, 0.80, 0.70),
		"accent": Color(0.76, 0.20, 0.18),
		"warm_light_pos": Vector3(0.0, 1.3, 0.0),
		"warm_light_color": Color(1.0, 0.60, 0.28),
		"warm_light_range": 16.0,
		"warm_light_energy": 0.42,
		"ground_ramp": [
			Color(0.070, 0.100, 0.080), Color(0.100, 0.145, 0.105),
			Color(0.140, 0.185, 0.130), Color(0.185, 0.225, 0.165),
			Color(0.245, 0.275, 0.215),
		],
		"wall_ramp": [
			Color(0.090, 0.095, 0.085), Color(0.140, 0.140, 0.120),
			Color(0.195, 0.185, 0.155), Color(0.260, 0.235, 0.190),
			Color(0.340, 0.300, 0.235),
		],
		"plaza_ramp": [
			Color(0.16, 0.17, 0.15), Color(0.24, 0.24, 0.20),
			Color(0.32, 0.31, 0.26), Color(0.40, 0.38, 0.32),
			Color(0.48, 0.45, 0.38),
		],
	},
	"ruins": {
		"sky_top": Color(0.035, 0.030, 0.085),
		"sky_horizon": Color(0.38, 0.24, 0.30),
		"sky_curve": 0.16,
		"ground_horizon": Color(0.16, 0.14, 0.20),
		"ground_bottom": Color(0.012, 0.012, 0.022),
		"sun_color": Color(0.82, 0.74, 0.90),
		"sun_energy": 0.80,
		"ambient_color": Color(0.36, 0.34, 0.56),
		"ambient_energy": 0.70,
		"fog_color": Color(0.16, 0.15, 0.24),
		"fog_density": 0.022,
		"fill_color": Color(0.55, 0.45, 0.90),
		"fill_energy": 0.36,
		"fire": Color(0.62, 0.52, 1.0),
		"rune": Color(0.70, 0.44, 0.98),
		"accent": Color(0.62, 0.12, 0.22),
		"warm_light_pos": Vector3(0.0, 1.2, 0.0),
		"warm_light_color": Color(0.58, 0.74, 1.0),
		"warm_light_range": 13.0,
		"warm_light_energy": 0.30,
		"ground_ramp": [
			Color(0.075, 0.075, 0.105), Color(0.110, 0.110, 0.150),
			Color(0.155, 0.150, 0.195), Color(0.215, 0.205, 0.245),
			Color(0.290, 0.275, 0.300),
		],
		"wall_ramp": [
			Color(0.085, 0.085, 0.105), Color(0.130, 0.130, 0.155),
			Color(0.180, 0.178, 0.200), Color(0.240, 0.232, 0.250),
			Color(0.315, 0.300, 0.315),
		],
		"plaza_ramp": [
			Color(0.16, 0.15, 0.20), Color(0.23, 0.22, 0.27),
			Color(0.30, 0.29, 0.34), Color(0.38, 0.36, 0.41),
			Color(0.46, 0.44, 0.48),
		],
	},
}

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}
static var _tex: Dictionary = {}
static var _envs: Dictionary = {}


# --- ПРОФИЛИ -----------------------------------------------------------------

static func _profile(id: String) -> Dictionary:
	return PROFILES.get(id, PROFILES["arena"])


# --- CEL-МАТЕРИАЛЫ -----------------------------------------------------------

## Лениво загруженная handpainted-текстура. Если PNG ещё не импортирован
## редактором, возвращаем совместимый фолбэк (paint/stone), чтобы сцена
## не падала при первом запуске.
static func _kind_texture(kind: String) -> Texture2D:
	var key := "kindtex:" + kind
	if _tex.has(key):
		return _tex[key]
	var path: String = str(TEX_PATHS.get(kind, ""))
	if path != "" and ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			_tex[key] = res
			return res
	return Cel.STONE_TEX if kind == "rune" else Cel.PAINT_TEX


## Кэшированный toon-материал EnvKit. Cel.material кэширует по внешнему виду,
## но туман зависит от профиля и от Settings.fog, а unshaded-шейдер встроенный
## туман Godot не получает. Поэтому держим собственную копию параметров шаблона
## (кэш Cel не мутируем — им пользуются юниты) и дописываем туман.
static func _cel(
	key: String,
	kind: String,
	tint: Color,
	strength: float,
	tex_scale_value: float,
	profile: String,
	vertex_color := true,
	triplanar_flag := true,
	bands := 3.0,
	rim := 0.18,
	uv_tiles := Vector2.ONE
) -> ShaderMaterial:
	key = "%s|uv:%s" % [key, str(uv_tiles)]
	if _mats.has(key):
		return _mats[key]
	# Новые kind'ы берут базу из paint/stone и получают свою текстуру ниже.
	var base_kind := kind
	if TEX_PATHS.has(kind):
		base_kind = "stone" if kind == "rune" else "paint"
	var base := Cel.material(
		base_kind, tint, strength, tex_scale_value, vertex_color, bands, rim,
		triplanar_flag, uv_tiles, true
	)
	var m := ShaderMaterial.new()
	m.shader = base.shader
	for param in [
		"use_texture", "albedo_tex", "texture_strength", "triplanar", "tex_scale",
		"use_vertex_color", "tint", "bands", "rim_strength", "uv_tiles", "triplanar_object"
	]:
		m.set_shader_parameter(param, base.get_shader_parameter(param))
	if TEX_PATHS.has(kind):
		m.set_shader_parameter("use_texture", true)
		m.set_shader_parameter("albedo_tex", _kind_texture(kind))
	var p := _profile(profile)
	m.set_shader_parameter("fog_density", float(p["fog_density"]) if Settings.fog else 0.0)
	m.set_shader_parameter("fog_color", p["fog_color"])
	# Точечный тёплый/холодный свет костра/алтаря: unshaded Cel не получает OmniLight3D.
	m.set_shader_parameter("warm_light_pos", p.get("warm_light_pos", Vector3.ZERO))
	m.set_shader_parameter("warm_light_color", p.get("warm_light_color", Color.WHITE))
	m.set_shader_parameter("warm_light_range", float(p.get("warm_light_range", 0.0)))
	m.set_shader_parameter("warm_light_energy", float(p.get("warm_light_energy", 0.0)))
	_mats[key] = m
	return m


# --- ПРОЦЕДУРНЫЕ ТЕКСТУРЫ ----------------------------------------------------

## Мягкое радиальное пятно (виньетка, свечение, дым, искры).
static func radial_texture(size := 128, tint := Color.WHITE) -> Texture2D:
	var key := "radial:%d:%s" % [size, tint.to_html()]
	if _tex.has(key):
		return _tex[key]
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var radius := float(size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) / radius
			var a := clampf(1.0 - d, 0.0, 1.0)
			a = a * a
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, tint.a * a))
	var tex := ImageTexture.create_from_image(img)
	_tex[key] = tex
	return tex


## Виньетка: прозрачный центр, цветные края.
static func vignette_texture(size := 128, tint := Color(0.5, 0.0, 0.03, 1.0), power := 2.0) -> Texture2D:
	var key := "vignette:%d:%s:%.2f" % [size, tint.to_html(), power]
	if _tex.has(key):
		return _tex[key]
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(size, size) * 0.5
	var radius := float(size) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(float(x) + 0.5, float(y) + 0.5).distance_to(center) / radius
			var a := clampf((d - 0.28) / 0.72, 0.0, 1.0)
			a = pow(a, power)
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, tint.a * a))
	var tex := ImageTexture.create_from_image(img)
	_tex[key] = tex
	return tex


## Текстура для CPUParticles2D: мягкий круг с прозрачным краем.
static func soft_texture(size := 64, tint := Color.WHITE) -> Texture2D:
	return radial_texture(size, tint)


static func gradient_texture(colors: Array, offsets: Array, vertical := true, size := 64) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = _floats(offsets)
	g.colors = _colors(colors)
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = size
	tex.height = size
	tex.fill_from = Vector2(0.0, 0.0)
	tex.fill_to = Vector2(0.0, 1.0) if vertical else Vector2(1.0, 0.0)
	return tex


## Радиальный градиент для виньетки: прозрачный центр, тёмные края.
static func gradient_vignette(inner: Color, outer: Color, size := 256) -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	g.colors = PackedColorArray([inner, inner, outer])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = size
	tex.height = size
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	return tex


static func _floats(values: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for v in values:
		out.append(float(v))
	return out


static func _colors(values: Array) -> PackedColorArray:
	var out := PackedColorArray()
	for v in values:
		out.append(v)
	return out


static func _noise_texture(key: String, seed_value: int, frequency: float, colors: Array, offsets: Array, noise_type := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> NoiseTexture2D:
	if _tex.has(key):
		return _tex[key]
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = frequency
	n.noise_type = noise_type
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 4
	n.fractal_gain = 0.55
	if noise_type == FastNoiseLite.TYPE_CELLULAR:
		n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		n.cellular_jitter = 0.85
	var tex := NoiseTexture2D.new()
	tex.width = 256
	tex.height = 256
	tex.seamless = true
	tex.seamless_blend_skirt = 0.12
	tex.noise = n
	tex.color_ramp = gradient_texture(colors, offsets, true, 64).gradient
	_tex[key] = tex
	return tex


# --- МАТЕРИАЛЫ ---------------------------------------------------------------

## Земля: крупные плиты, но текстура почти не затемняет — сцена не проваливается.
## PlaneMesh имеет UV 0..1 на весь пол, поэтому режим UV (triplanar=false) даёт
## один крупный тайл: при strength 0.09 это только лёгкая вариация цвета.
static func ground_material(profile: String) -> ShaderMaterial:
	var key := "ground:" + profile
	if _mats.has(key):
		return _mats[key]
	var p := _profile(profile)
	var g: Color = p["ground_ramp"][2]
	var tint := Color(g.r * 1.40, g.g * 1.38, g.b * 1.32)
	# UV-тайлинг вручную: PlaneMesh имеет UV 0..1, tex_scale в UV-режиме не работает.
	return _cel(key, "stone", tint, 0.32, 0.08, profile, true, false, 3.0, 0.10, Vector2(6.0, 4.0))


## Стены: triplanar, крупные плиты (tile ≈ 8 м, плита ≈ 1 м).
static func wall_material(profile: String) -> ShaderMaterial:
	var key := "wall:" + profile
	if _mats.has(key):
		return _mats[key]
	var p := _profile(profile)
	var w: Color = p["wall_ramp"][3]
	var tint := Color(w.r * 1.90, w.g * 1.90, w.b * 1.85)
	return _cel(key, "stone", tint, 0.38, 0.12, profile, true, true, 3.0, 0.18)


## Укрытия и обломки: темнее стены, чтобы силуэт читался.
static func cover_material(profile: String) -> ShaderMaterial:
	var key := "cover:" + profile
	if _mats.has(key):
		return _mats[key]
	var p := _profile(profile)
	var w: Color = p["wall_ramp"][3]
	var tint := Color(w.r * 1.50, w.g * 1.45, w.b * 1.50)
	return _cel(key, "stone", tint, 0.42, 0.24, profile, true, true, 3.0, 0.16)


## Дорожка: UV бокса вытянуты вдоль полосы, поэтому текстура едва заметна.
static func road_material(profile: String) -> ShaderMaterial:
	var key := "road:" + profile
	if _mats.has(key):
		return _mats[key]
	var p := _profile(profile)
	var w: Color = p["wall_ramp"][2]
	var tint := Color(w.r * 1.55, w.g * 1.58, w.b * 1.55)
	return _cel(key, "stone", tint, 0.30, 0.18, profile, true, false, 3.0, 0.10, Vector2(1.0, 3.0))


## Светлая мощёная площадка: читается как камень, а не как тёмный бугор.
static func plaza_material(profile: String) -> ShaderMaterial:
	var key := "plaza:" + profile
	if _mats.has(key):
		return _mats[key]
	var p := _profile(profile)
	var q: Color = p["plaza_ramp"][3]
	var tint := Color(q.r * 1.20, q.g * 1.20, q.b * 1.16)
	return _cel(key, "stone", tint, 0.40, 0.16, profile, true, false, 3.0, 0.14, Vector2(3.0, 3.0))


static func wood_material(profile := "arena") -> ShaderMaterial:
	var key := "wood:" + profile
	if _mats.has(key):
		return _mats[key]
	# Мелкие пропы: трипланар, чтобы доски читались на любой грани.
	return _cel(key, "wood", Color(0.92, 0.82, 0.68), 0.88, 0.62, profile, true, true, 3.0, 0.12)


static func bark_material(profile := "arena") -> ShaderMaterial:
	var key := "bark:" + profile
	if _mats.has(key):
		return _mats[key]
	return _cel(key, "bark", Color(0.95, 0.90, 0.78), 0.90, 0.52, profile, true, true, 3.0, 0.10)


static func rock_material(profile: String) -> ShaderMaterial:
	var key := "rock:" + profile
	if _mats.has(key):
		return _mats[key]
	return _cel(key, "stone", Color(0.50, 0.52, 0.48), 0.45, 0.40, profile, true, true, 3.0, 0.16)


static func cloth_material(profile := "arena") -> ShaderMaterial:
	var key := "cloth:" + profile
	if _mats.has(key):
		return _mats[key]
	# UV квадов/знамён/палаток: крупные складки без трипланарных швов.
	return _cel(key, "cloth", Color(0.98, 0.97, 0.94), 0.58, 1.00, profile, true, false, 3.0, 0.12)


static func metal_material(profile := "arena") -> ShaderMaterial:
	var key := "metal:" + profile
	if _mats.has(key):
		return _mats[key]
	# Кованое железо/бронза: матовые царапины, без PBR-глянца.
	return _cel(key, "metal", Color(0.90, 0.86, 0.78), 0.82, 0.72, profile, true, true, 3.0, 0.15)


static func leather_material(profile := "arena") -> ShaderMaterial:
	var key := "leather:" + profile
	if _mats.has(key):
		return _mats[key]
	return _cel(key, "leather", Color(0.92, 0.82, 0.68), 0.84, 0.60, profile, true, true, 3.0, 0.11)


## Вырезанные руны на камне (emissive-руны остаются отдельными).
static func runed_stone_material(profile := "arena") -> ShaderMaterial:
	var key := "runed:" + profile
	if _mats.has(key):
		return _mats[key]
	return _cel(key, "rune", Color(0.88, 0.88, 0.84), 0.70, 0.55, profile, true, true, 3.0, 0.14)


## Трава/крона: Cel.foliage (ветер, градиент корень→кончик). Текстура не нужна.
static func foliage_material(profile := "arena", canopy := false) -> ShaderMaterial:
	var key := "foliage:%s:%s" % [profile, str(canopy)]
	if _mats.has(key):
		return _mats[key]
	var top: Color
	var bottom: Color
	var sway: float
	match profile:
		"camp":
			top = Color(0.56, 0.68, 0.36)
			bottom = Color(0.21, 0.31, 0.16)
			sway = 0.16
		"ruins":
			top = Color(0.48, 0.58, 0.46)
			bottom = Color(0.18, 0.26, 0.26)
			sway = 0.14
		_:
			top = Color(0.52, 0.64, 0.36)
			bottom = Color(0.19, 0.28, 0.15)
			sway = 0.17
	if canopy:
		top = top.lerp(Color(0.42, 0.56, 0.28), 0.30)
		bottom = bottom.darkened(0.06)
		sway *= 0.32
	var m := Cel.foliage(top, bottom, sway, false, 0.0)
	_mats[key] = m
	return m


## Мох/лишайник на камне: текстура коры/листвы с зелёным тинтом, без ветра.
static func moss_material(profile := "arena") -> ShaderMaterial:
	var key := "moss:" + profile
	if _mats.has(key):
		return _mats[key]
	return _cel(key, "bark", Color(0.55, 0.78, 0.44), 0.85, 0.90, profile, true, true, 3.0, 0.08)


## Аддитивная энергия (кольцо/заливка) для рунных кругов, порталов и обелисков.
static func magic_material(color: Color, ring := 0.0, tag := "") -> ShaderMaterial:
	var key := "magic:%s:%.2f:%s" % [color.to_html(), ring, tag]
	if _mats.has(key):
		return _mats[key]
	var m := Cel.magic(color, color.lightened(0.55), ring)
	_mats[key] = m
	return m


static func emissive(color: Color, energy := 1.2, alpha := 1.0, billboard := false) -> StandardMaterial3D:
	var key := "emit:%s:%.2f:%.2f:%s" % [color.to_html(), energy, alpha, str(billboard)]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
	_mats[key] = m
	return m


static func rune_material(color: Color, energy := 1.1, alpha := 0.6) -> StandardMaterial3D:
	return emissive(color, energy, alpha)


static func particle_material(tint: Color, additive := false, size := 32) -> StandardMaterial3D:
	var key := "part:%s:%s:%d" % [tint.to_html(), str(additive), size]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.albedo_texture = soft_texture(size, Color.WHITE)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	m.vertex_color_use_as_albedo = true
	_mats[key] = m
	return m


# --- МЕШИ (кэш, низкая полигональность) --------------------------------------

static func box(size: Vector3) -> BoxMesh:
	var key := "box:%s" % str(size)
	if _meshes.has(key):
		return _meshes[key]
	var m := BoxMesh.new()
	m.size = size
	_meshes[key] = m
	return m


static func cylinder(top: float, bottom: float, height: float, segments := 8) -> CylinderMesh:
	var key := "cyl:%.3f:%.3f:%.3f:%d" % [top, bottom, height, segments]
	if _meshes.has(key):
		return _meshes[key]
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = segments
	m.rings = 1
	_meshes[key] = m
	return m


static func sphere(radius: float, height: float, segments := 8, rings := 4) -> SphereMesh:
	var key := "sph:%.3f:%.3f:%d:%d" % [radius, height, segments, rings]
	if _meshes.has(key):
		return _meshes[key]
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = segments
	m.rings = rings
	_meshes[key] = m
	return m


static func quad(size: Vector2) -> QuadMesh:
	var key := "quad:%s" % str(size)
	if _meshes.has(key):
		return _meshes[key]
	var m := QuadMesh.new()
	m.size = size
	_meshes[key] = m
	return m


static func _merge(parts: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for item in parts:
		var mesh: Mesh = item[0]
		var xform: Transform3D = item[1]
		st.append_from(mesh, 0, xform)
	return st.commit()


static func tree_mesh() -> ArrayMesh:
	if _meshes.has("tree"):
		return _meshes["tree"]
	var parts: Array = []
	# Ствол с корневыми лапами: низкая полигональность, но живой силуэт.
	parts.append([cylinder(0.13, 0.30, 3.9, 6), Transform3D(Basis(), Vector3(0.0, 1.95, 0.0))])
	for i in 3:
		var ang := TAU * float(i) / 3.0 + 0.5
		var root_basis := Basis(Vector3.UP, ang) * Basis(Vector3.BACK, deg_to_rad(58.0))
		parts.append([cylinder(0.03, 0.15, 0.85, 4),
			Transform3D(root_basis, Vector3(cos(ang) * 0.20, 0.30, sin(ang) * 0.20))])
	# Короткие ветви спрятаны внутри кроны: длинные тёмные цилиндры сверху
	# читались как чёрные доски над деревьями.
	for i in 2:
		var ang := TAU * float(i) / 2.0 + 0.7
		var branch_basis := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, 0.9)
		parts.append([cylinder(0.02, 0.07, 0.62, 5),
			Transform3D(branch_basis, Vector3(cos(ang) * 0.18, 2.55, sin(ang) * 0.18))])
	var mesh := _merge(parts) as ArrayMesh
	_meshes["tree"] = mesh
	return mesh


## Крупные «пятна» листвы: несколько широких квадов с UV 0..1 от низа к верху.
## Cel.foliage качает их ветром; cull_disabled, поэтому видны с любой стороны.
static func canopy_mesh() -> ArrayMesh:
	if _meshes.has("canopy"):
		return _meshes["canopy"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Крона — 7 низкополигональных «облаков» вместо плоских карточек:
	# сверху читается как объёмная листва, а не как зелёные доски.
	var blobs := [
		[Vector3(0.0, 2.75, 0.0), Vector3(1.05, 0.72, 1.05)],
		[Vector3(0.62, 2.55, 0.18), Vector3(0.72, 0.55, 0.72)],
		[Vector3(-0.58, 2.58, -0.12), Vector3(0.68, 0.52, 0.68)],
		[Vector3(0.12, 2.45, -0.58), Vector3(0.64, 0.50, 0.64)],
		[Vector3(-0.18, 2.42, 0.60), Vector3(0.62, 0.48, 0.62)],
		[Vector3(0.0, 3.12, 0.0), Vector3(0.70, 0.50, 0.70)],
		[Vector3(0.34, 2.88, -0.34), Vector3(0.56, 0.44, 0.56)],
	]
	var blob_mesh := sphere(1.0, 1.0, 7, 5)
	for b in blobs:
		var pos: Vector3 = b[0]
		var scl: Vector3 = b[1]
		st.append_from(blob_mesh, 0, Transform3D(Basis().scaled(scl), pos))
	var mesh := st.commit() as ArrayMesh
	_meshes["canopy"] = mesh
	return mesh


static func column_mesh() -> ArrayMesh:
	if _meshes.has("column"):
		return _meshes["column"]
	var parts: Array = [
		[box(Vector3(1.55, 0.4, 1.55)), Transform3D(Basis(), Vector3(0.0, 0.2, 0.0))],
		[box(Vector3(1.28, 0.22, 1.28)), Transform3D(Basis(Vector3.UP, 0.12), Vector3(0.0, 0.48, 0.0))],
		[cylinder(0.38, 0.52, 3.5, 8), Transform3D(Basis(), Vector3(0.0, 2.15, 0.0))],
		[box(Vector3(1.25, 0.28, 1.25)), Transform3D(Basis(), Vector3(0.0, 4.0, 0.0))],
		[box(Vector3(0.80, 0.45, 0.80)), Transform3D(Basis(Vector3.UP, 0.3), Vector3(0.10, 4.35, 0.0))],
		# Скол на капители: обломок, а не ровная коробка.
		[box(Vector3(0.46, 0.30, 0.42)), Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, 0.4), Vector3(0.72, 4.05, 0.18))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["column"] = mesh
	return mesh


static func sconce_mesh() -> ArrayMesh:
	if _meshes.has("sconce"):
		return _meshes["sconce"]
	var parts: Array = [
		[box(Vector3(0.18, 0.55, 0.16)), Transform3D(Basis(), Vector3(0.0, 1.95, 0.10))],
		[box(Vector3(0.16, 0.16, 0.42)), Transform3D(Basis(), Vector3(0.0, 2.18, 0.28))],
		[cylinder(0.24, 0.13, 0.22, 6), Transform3D(Basis(), Vector3(0.0, 2.32, 0.42))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["sconce"] = mesh
	return mesh


static func brazier_mesh() -> ArrayMesh:
	if _meshes.has("brazier"):
		return _meshes["brazier"]
	var parts: Array = [
		[cylinder(0.16, 0.30, 0.85, 6), Transform3D(Basis(), Vector3(0.0, 0.42, 0.0))],
		[cylinder(0.52, 0.30, 0.34, 8), Transform3D(Basis(), Vector3(0.0, 0.98, 0.0))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["brazier"] = mesh
	return mesh


static func tent_mesh() -> ArrayMesh:
	if _meshes.has("tent"):
		return _meshes["tent"]
	var parts: Array = [
		[cylinder(0.0, 1.62, 2.05, 7), Transform3D(Basis(), Vector3(0.0, 1.08, 0.0))],
		# Нижняя юбка и подвёрнутый край: палатка, а не гладкий конус.
		[cylinder(1.56, 1.74, 0.40, 7), Transform3D(Basis(), Vector3(0.0, 0.20, 0.0))],
		[box(Vector3(1.92, 0.18, 0.18)), Transform3D(Basis(Vector3.UP, 0.35), Vector3(0.0, 2.14, 0.0))],
		[cylinder(0.10, 0.10, 1.90, 5),
			Transform3D(Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.35), Vector3(0.0, 2.20, 0.0))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["tent"] = mesh
	return mesh


## Травинки: узкие квады с UV.y = 0 у корня и 1 у кончика (для Cel.foliage).
## Один Mesh на MultiMesh: вся трава — один draw call, ветер в шейдере.
static func tuft_mesh() -> ArrayMesh:
	if _meshes.has("tuft"):
		return _meshes["tuft"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var ang := TAU * float(i) / 5.0 + 0.21
		var side := Vector3(cos(ang + PI * 0.5), 0.0, sin(ang + PI * 0.5))
		var base := Vector3(cos(ang) * 0.045, 0.0, sin(ang) * 0.045)
		var height := 0.50 - float(i % 3) * 0.065
		var lean := Vector3(cos(ang) * 0.11, 0.0, sin(ang) * 0.11)
		var half := 0.047 - float(i % 2) * 0.012
		var bl := base - side * half
		var br := base + side * half
		var tl := base + lean + Vector3(0.0, height, 0.0) - side * (half * 0.22)
		var tr := base + lean + Vector3(0.0, height, 0.0) + side * (half * 0.22)
		for corner in [[bl, Vector2(0.0, 0.0)], [br, Vector2(1.0, 0.0)], [tr, Vector2(1.0, 1.0)],
				[bl, Vector2(0.0, 0.0)], [tr, Vector2(1.0, 1.0)], [tl, Vector2(0.0, 1.0)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(corner[1])
			st.add_vertex(corner[0])
	var mesh := st.commit() as ArrayMesh
	_meshes["tuft"] = mesh
	return mesh


## Знамёночное полотно: сетка с крупными складками и рваным низом.
static func banner_mesh() -> ArrayMesh:
	if _meshes.has("banner"):
		return _meshes["banner"]
	var cols := 4
	var rows := 6
	var w := 1.55
	var h := 2.05
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var verts: Array = []
	for j in rows + 1:
		for i in cols + 1:
			var u := float(i) / float(cols)
			var v := float(j) / float(rows)
			var y := (v - 0.5) * h
			if j == 0 and (i == 1 or i == 3):
				y += 0.17
			var z := sin(u * PI * 1.6 + v * 2.2) * 0.10 * (0.75 - 0.25 * v)
			verts.append(Vector3((u - 0.5) * w, y, z))
	var stride := cols + 1
	for j in rows:
		for i in cols:
			var a := j * stride + i
			var b := a + 1
			var c := a + stride
			var d := c + 1
			for corner in [[verts[a], Vector2(float(i) / float(cols), float(j) / float(rows))],
					[verts[b], Vector2(float(i + 1) / float(cols), float(j) / float(rows))],
					[verts[d], Vector2(float(i + 1) / float(cols), float(j + 1) / float(rows))],
					[verts[a], Vector2(float(i) / float(cols), float(j) / float(rows))],
					[verts[d], Vector2(float(i + 1) / float(cols), float(j + 1) / float(rows))],
					[verts[c], Vector2(float(i) / float(cols), float(j + 1) / float(rows))]]:
				st.set_uv(corner[1])
				st.add_vertex(corner[0])
	st.generate_normals()
	var mesh := st.commit() as ArrayMesh
	_meshes["banner"] = mesh
	return mesh


## Древко с перекладиной и навершием.
static func banner_pole_mesh() -> ArrayMesh:
	if _meshes.has("banner_pole"):
		return _meshes["banner_pole"]
	var parts: Array = [
		[box(Vector3(0.07, 2.60, 0.07)), Transform3D(Basis(), Vector3.ZERO)],
		[box(Vector3(1.82, 0.08, 0.08)), Transform3D(Basis(), Vector3(0.0, 1.02, 0.0))],
		[box(Vector3(0.12, 0.15, 0.12)), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.0, 1.34, 0.0))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["banner_pole"] = mesh
	return mesh


static func crate_mesh() -> ArrayMesh:
	if _meshes.has("crate"):
		return _meshes["crate"]
	var parts: Array = [
		[box(Vector3(0.84, 0.74, 0.84)), Transform3D(Basis(), Vector3(0.0, 0.37, 0.0))],
	]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			parts.append([box(Vector3(0.10, 0.86, 0.10)),
				Transform3D(Basis(), Vector3(sx * 0.40, 0.43, sz * 0.40))])
	for sz in [-1.0, 1.0]:
		parts.append([box(Vector3(0.96, 0.08, 0.10)), Transform3D(Basis(), Vector3(0.0, 0.72, sz * 0.40))])
		parts.append([box(Vector3(0.96, 0.08, 0.10)), Transform3D(Basis(), Vector3(0.0, 0.12, sz * 0.40))])
		parts.append([box(Vector3(0.07, 0.90, 0.06)),
			Transform3D(Basis(Vector3.BACK, 0.72), Vector3(0.0, 0.42, sz * 0.45))])
	for sx in [-1.0, 1.0]:
		parts.append([box(Vector3(0.10, 0.08, 0.96)), Transform3D(Basis(), Vector3(sx * 0.40, 0.72, 0.0))])
	var mesh := _merge(parts) as ArrayMesh
	_meshes["crate"] = mesh
	return mesh


static func barrel_mesh() -> ArrayMesh:
	if _meshes.has("barrel"):
		return _meshes["barrel"]
	var parts: Array = [
		[cylinder(0.30, 0.36, 0.90, 8), Transform3D(Basis(), Vector3(0.0, 0.45, 0.0))],
		[cylinder(0.375, 0.375, 0.07, 8), Transform3D(Basis(), Vector3(0.0, 0.16, 0.0))],
		[cylinder(0.385, 0.385, 0.07, 8), Transform3D(Basis(), Vector3(0.0, 0.45, 0.0))],
		[cylinder(0.355, 0.355, 0.07, 8), Transform3D(Basis(), Vector3(0.0, 0.74, 0.0))],
		[cylinder(0.26, 0.26, 0.03, 8), Transform3D(Basis(), Vector3(0.0, 0.905, 0.0))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["barrel"] = mesh
	return mesh


## Мешок/скатка из кожи: тёмный низ, перевязанное горло.
static func sack_mesh() -> ArrayMesh:
	if _meshes.has("sack"):
		return _meshes["sack"]
	var parts: Array = [
		[sphere(0.40, 0.62, 7, 4), Transform3D(Basis(), Vector3(0.0, 0.26, 0.0))],
		[cylinder(0.09, 0.15, 0.22, 6), Transform3D(Basis(), Vector3(0.0, 0.60, 0.0))],
		[cylinder(0.12, 0.12, 0.05, 6), Transform3D(Basis(), Vector3(0.0, 0.70, 0.0))],
		[sphere(0.10, 0.16, 5, 2), Transform3D(Basis(), Vector3(0.0, 0.78, 0.0))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["sack"] = mesh
	return mesh


## Каменная плита для стен/площади (тонкий бокс, ориентация — инстансом).
static func wall_plate_mesh() -> ArrayMesh:
	if _meshes.has("wall_plate"):
		return _meshes["wall_plate"]
	var mesh := _merge([[box(Vector3(1.0, 0.8, 0.14)), Transform3D(Basis(), Vector3.ZERO)]]) as ArrayMesh
	_meshes["wall_plate"] = mesh
	return mesh


## Стела с вырезанными рунами (текстура cel_rune, emissive — отдельно).
static func rune_slab_mesh() -> ArrayMesh:
	if _meshes.has("rune_slab"):
		return _meshes["rune_slab"]
	var parts: Array = [
		[box(Vector3(0.86, 1.25, 0.13)), Transform3D(Basis(), Vector3(0.0, 0.63, 0.0))],
		[box(Vector3(1.02, 0.16, 0.28)), Transform3D(Basis(), Vector3(0.0, 0.08, 0.0))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["rune_slab"] = mesh
	return mesh


## Костровой треножник с котелком: кованое железо, без света.
static func tripod_mesh() -> ArrayMesh:
	if _meshes.has("tripod"):
		return _meshes["tripod"]
	var parts: Array = []
	for i in 3:
		var ang := TAU * float(i) / 3.0
		var leg_basis := Basis(Vector3.UP, ang) * Basis(Vector3.RIGHT, deg_to_rad(20.0))
		parts.append([box(Vector3(0.055, 1.65, 0.055)),
			Transform3D(leg_basis, Vector3(cos(ang) * 0.30, 0.82, sin(ang) * 0.30))])
	parts.append([cylinder(0.34, 0.34, 0.05, 8), Transform3D(Basis(), Vector3(0.0, 1.25, 0.0))])
	parts.append([cylinder(0.21, 0.15, 0.26, 8), Transform3D(Basis(), Vector3(0.0, 0.98, 0.0))])
	parts.append([box(Vector3(0.05, 0.28, 0.05)), Transform3D(Basis(), Vector3(0.0, 1.38, 0.0))])
	var mesh := _merge(parts) as ArrayMesh
	_meshes["tripod"] = mesh
	return mesh


## Дальние руины: арка с обломками вместо ровной коробки.
static func ruin_arch_mesh() -> ArrayMesh:
	if _meshes.has("ruin_arch"):
		return _meshes["ruin_arch"]
	var parts: Array = [
		[box(Vector3(1.10, 4.20, 1.10)), Transform3D(Basis(), Vector3(-2.40, 2.10, 0.0))],
		[box(Vector3(1.10, 3.40, 1.10)), Transform3D(Basis(), Vector3(2.40, 1.70, 0.0))],
		[box(Vector3(6.00, 0.70, 1.20)), Transform3D(Basis(Vector3.BACK, 0.035), Vector3(0.0, 4.10, 0.0))],
		[box(Vector3(1.30, 0.70, 1.20)), Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.85, 0.35, 0.72))],
		[box(Vector3(0.90, 0.50, 1.00)), Transform3D(Basis(Vector3.UP, -0.5), Vector3(-1.30, 0.25, 0.55))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["ruin_arch"] = mesh
	return mesh


static func obelisk_mesh() -> ArrayMesh:
	if _meshes.has("obelisk"):
		return _meshes["obelisk"]
	var parts: Array = [
		[box(Vector3(1.15, 0.32, 1.15)), Transform3D(Basis(), Vector3(0.0, 0.16, 0.0))],
		[box(Vector3(1.34, 0.16, 1.34)), Transform3D(Basis(Vector3.UP, 0.08), Vector3(0.0, 0.06, 0.0))],
		[cylinder(0.22, 0.44, 2.25, 4), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.0, 1.44, 0.0))],
		[cylinder(0.06, 0.22, 0.38, 4), Transform3D(Basis(Vector3.UP, PI * 0.25), Vector3(0.0, 2.74, 0.0))],
		# Сколотая грань у основания.
		[box(Vector3(0.34, 0.28, 0.26)), Transform3D(Basis(Vector3.UP, 0.7) * Basis(Vector3.BACK, 0.3), Vector3(0.56, 0.28, 0.22))],
	]
	var mesh := _merge(parts) as ArrayMesh
	_meshes["obelisk"] = mesh
	return mesh


static func drum_mesh() -> CylinderMesh:
	return cylinder(0.42, 0.46, 1.5, 8)


# --- MULTIMESH-ХЕЛПЕРЫ -------------------------------------------------------

static func _multi(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, transforms: Array, colors: Array = []) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.use_colors = not colors.is_empty()
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
		if not colors.is_empty():
			mm.set_instance_color(i, colors[i % colors.size()])
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if OS.get_environment("QA_HIDE_ALL") == "1" or node_name in OS.get_environment("QA_HIDE").split(","):
		node.visible = false
	parent.add_child(node)
	return node


## Дополнительный проп из Blockbench (.bbmodel) — если файл уже создан.
static func _bb_prop(parent: Node3D, path: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> void:
	var model := BBModel.load_model(path, scale)
	if model == null:
		return
	model.position = pos + Vector3(0.0, 0.06, 0.0)
	model.rotation.y = yaw
	parent.add_child(model)


static func _mesh_node(parent: Node3D, node_name: String, mesh: Mesh, mat: Material, pos: Vector3, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos
	mi.rotation.y = rot_y
	return mi


static func _transform(pos: Vector3, yaw := 0.0, scale := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(scale, scale, scale)), pos)


# --- ПРУДЫ, КАМЕННАЯ ОТДЕЛКА, МАГИЯ ------------------------------------------

static func _pond_info(profile: String) -> Dictionary:
	return PONDS.get(profile, PONDS["arena"])


static func _near_pond(profile: String, pos: Vector3, margin := 1.2) -> bool:
	var info := _pond_info(profile)
	var center: Vector3 = info["pos"]
	var radius: float = info["radius"]
	return Vector2(pos.x - center.x, pos.z - center.z).length() < radius + margin


## Один диск воды = один draw call; вокруг добавляем камни/камыш в уже
## существующие MultiMesh-группы, поэтому новых draw calls они не дают.
static func _add_pond(root: Node3D, profile: String) -> void:
	var info := _pond_info(profile)
	var center: Vector3 = info["pos"]
	var tint: Color = info["tint"]
	WaterBody.create(root, center, float(info["radius"]), tint)


static func _pond_reeds(profile: String, rng: RandomNumberGenerator, xforms: Array, colors: Array, count := 12) -> void:
	var info := _pond_info(profile)
	var center: Vector3 = info["pos"]
	var radius: float = info["radius"]
	for i in count:
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.18, 0.18)
		var rr := radius + rng.randf_range(0.15, 0.85)
		xforms.append(_transform(
			Vector3(center.x + cos(ang) * rr, 0.0, center.z + sin(ang) * rr),
			rng.randf_range(0.0, TAU), rng.randf_range(1.35, 2.10)
		))
		var shade := rng.randf_range(0.85, 1.15)
		colors.append(Color(shade * 0.96, shade * 1.20, shade * 0.76))


static func _pond_stones(profile: String, rng: RandomNumberGenerator, xforms: Array, colors: Array, count := 7) -> void:
	var info := _pond_info(profile)
	var center: Vector3 = info["pos"]
	var radius: float = info["radius"]
	for i in count:
		var ang := TAU * float(i) / float(count) + rng.randf_range(-0.22, 0.22)
		var rr := radius + rng.randf_range(0.30, 1.05)
		xforms.append(_transform(
			Vector3(center.x + cos(ang) * rr, 0.05, center.z + sin(ang) * rr),
			rng.randf_range(0.0, TAU), rng.randf_range(0.18, 0.38)
		))
		var g := rng.randf_range(0.42, 0.68)
		colors.append(Color(g, g * 0.99, g * 0.91))


## Плиты, мох и рунные стелы на площади/стенах: руины вместо ровных коробок.
static func _ruin_dressing(root: Node3D, profile: String, rng: RandomNumberGenerator, plaza_radius := 5.0, walls := true) -> void:
	var plates: Array = []
	var plate_colors: Array = []
	for i in 16:
		var ang := TAU * float(i) / 16.0 + rng.randf_range(-0.07, 0.07)
		var rr := plaza_radius + rng.randf_range(0.25, 1.35)
		var yaw := -ang + rng.randf_range(-0.25, 0.25)
		var basis := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, deg_to_rad(86.0 + rng.randf_range(-4.0, 4.0)))
		plates.append(Transform3D(
			basis.scaled(Vector3(rng.randf_range(0.80, 1.50), 1.0, rng.randf_range(0.75, 1.35))),
			Vector3(cos(ang) * rr, 0.055, sin(ang) * rr)
		))
		var g := rng.randf_range(0.72, 0.98)
		plate_colors.append(Color(g, g * 0.99, g * 0.92))
	if walls:
		for i in 10:
			var x := rng.randf_range(-18.0, 18.0)
			var south := 1.0 if rng.randf() < 0.5 else -1.0
			var basis2 := (Basis(Vector3.UP, 0.0 if south < 0.0 else PI)
				* Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-14.0, -3.0))))
			plates.append(Transform3D(
				basis2.scaled(Vector3(rng.randf_range(1.0, 1.7), rng.randf_range(0.9, 1.4), 1.0)),
				Vector3(x, rng.randf_range(0.35, 0.60), south * 11.95)
			))
			var g2 := rng.randf_range(0.42, 0.72)
			plate_colors.append(Color(g2, g2 * 0.99, g2 * 0.92))
		for i in 6:
			var z := rng.randf_range(-9.5, 9.5)
			var east := 1.0 if rng.randf() < 0.5 else -1.0
			var basis3 := (Basis(Vector3.UP, -PI * 0.5 if east > 0.0 else PI * 0.5)
				* Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(-12.0, -3.0))))
			plates.append(Transform3D(
				basis3.scaled(Vector3(rng.randf_range(1.0, 1.6), rng.randf_range(0.9, 1.4), 1.0)),
				Vector3(east * 19.95, rng.randf_range(0.35, 0.60), z)
			))
			var g3 := rng.randf_range(0.42, 0.72)
			plate_colors.append(Color(g3, g3 * 0.99, g3 * 0.92))
	# Трещины — те же плиты, вытянутые в тонкие тёмные полосы (тот же MultiMesh).
	for i in 12:
		var ang := rng.randf_range(0.0, TAU)
		var rr := rng.randf_range(0.6, plaza_radius + 2.4)
		var basis_c := (Basis(Vector3.UP, rng.randf_range(0.0, TAU))
			* Basis(Vector3.RIGHT, deg_to_rad(88.0 + rng.randf_range(-3.0, 3.0))))
		plates.append(Transform3D(
			basis_c.scaled(Vector3(rng.randf_range(0.9, 2.2), rng.randf_range(0.04, 0.09), 0.10)),
			Vector3(cos(ang) * rr, 0.020, sin(ang) * rr)
		))
		var gc := rng.randf_range(0.10, 0.20)
		plate_colors.append(Color(gc, gc, gc * 1.02))
	if walls:
		for i in 6:
			var xc := rng.randf_range(-17.0, 17.0)
			var sw := 1.0 if rng.randf() < 0.5 else -1.0
			plates.append(Transform3D(
				Basis(Vector3.UP, 0.0 if sw < 0.0 else PI).scaled(Vector3(
					rng.randf_range(0.04, 0.08), rng.randf_range(0.7, 1.5), 0.10)),
				Vector3(xc, rng.randf_range(0.55, 1.05), sw * 11.93)
			))
			var gc2 := rng.randf_range(0.10, 0.20)
			plate_colors.append(Color(gc2, gc2, gc2 * 1.02))
	_multi(root, "StonePlates", wall_plate_mesh(), plaza_material(profile), plates, plate_colors)

	var moss: Array = []
	var moss_colors: Array = []
	for i in 28:
		var ang := rng.randf_range(0.0, TAU)
		var rr := plaza_radius + rng.randf_range(0.10, 3.20)
		moss.append(Transform3D(
			Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(
				rng.randf_range(0.45, 1.30), 1.0, rng.randf_range(0.45, 1.20))),
			Vector3(cos(ang) * rr, 0.035, sin(ang) * rr)
		))
		var c := rng.randf_range(0.55, 0.95)
		moss_colors.append(Color(c * 0.55, c * 0.82, c * 0.42))
	if walls:
		for i in 12:
			var x := rng.randf_range(-18.0, 18.0)
			var sz := 1.0 if rng.randf() < 0.5 else -1.0
			moss.append(Transform3D(
				Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(
					rng.randf_range(0.40, 1.00), 1.0, rng.randf_range(0.40, 0.90))),
				Vector3(x, 0.030, sz * rng.randf_range(11.15, 11.55))
			))
			var c2 := rng.randf_range(0.50, 0.85)
			moss_colors.append(Color(c2 * 0.55, c2 * 0.82, c2 * 0.42))
	_multi(root, "Moss", sphere(1.0, 0.12, 6, 2), moss_material(profile), moss, moss_colors)

	var slabs: Array = []
	var slab_colors: Array = []
	var slab_angles := [0.10, 0.40, 0.90, 1.40]
	for i in 4:
		var ang: float = PI * float(slab_angles[i])
		var rr := plaza_radius + rng.randf_range(2.0, 3.2)
		var basis4 := Basis(Vector3.UP, -ang + PI) * Basis(Vector3.RIGHT, deg_to_rad(rng.randf_range(4.0, 12.0)))
		slabs.append(Transform3D(basis4, Vector3(cos(ang) * rr, 0.0, sin(ang) * rr)))
		var g4 := rng.randf_range(0.56, 0.72)
		slab_colors.append(Color(g4, g4 * 0.99, g4 * 0.96))
	_multi(root, "RuneSlabs", rune_slab_mesh(), runed_stone_material(profile), slabs, slab_colors)


static func _add_sacks(root: Node3D, profile: String, rng: RandomNumberGenerator, spots: Array) -> void:
	var xforms: Array = []
	var colors: Array = []
	for pos in spots:
		var p: Vector3 = pos
		xforms.append(_transform(p, rng.randf_range(0.0, TAU), rng.randf_range(0.80, 1.20)))
		var s := rng.randf_range(0.78, 1.00)
		colors.append(Color(s, s * 0.86, s * 0.70))
	_multi(root, "Sacks", sack_mesh(), leather_material(profile), xforms, colors)


## Плоское аддитивное кольцо (UV-радиус magic.gdshader) — 1 draw call.
static func _magic_ring(root: Node3D, node_name: String, size: float, color: Color, pos: Vector3, ring := 0.42) -> void:
	var xf := Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(pos.x, pos.y, pos.z))
	_multi(root, node_name, quad(Vector2(size, size)), magic_material(color, ring, node_name), [xf])


static func _obelisk_energy(root: Node3D, spots: Array, color: Color, y := 0.035, size := 2.20) -> void:
	var xforms: Array = []
	for pos in spots:
		var p: Vector3 = pos
		xforms.append(Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(p.x, y, p.z)))
	_multi(root, "ObeliskEnergy", quad(Vector2(size, size)), magic_material(color, 0.90, "obelisk"), xforms)



# --- ОКРУЖЕНИЕ ---------------------------------------------------------------

static func environment(profile: String) -> Environment:
	if _envs.has(profile):
		return _envs[profile]
	var p := _profile(profile)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = p["sky_top"]
	sky_mat.sky_horizon_color = p["sky_horizon"]
	sky_mat.sky_curve = p["sky_curve"]
	sky_mat.sky_energy_multiplier = 0.9
	sky_mat.ground_bottom_color = p["ground_bottom"]
	sky_mat.ground_horizon_color = p["ground_horizon"]
	sky_mat.ground_curve = 0.12
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.10

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = p["ambient_color"]
	env.ambient_light_energy = p["ambient_energy"]
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.0
	env.fog_enabled = Settings.fog
	env.fog_light_color = p["fog_color"]
	env.fog_light_energy = 0.55
	env.fog_sun_scatter = 0.15
	env.fog_density = p["fog_density"]
	env.fog_aerial_perspective = 0.25
	env.fog_sky_affect = 0.45
	_envs[profile] = env
	return env


static func apply_environment(world_env: WorldEnvironment, profile: String) -> void:
	if world_env == null:
		return
	world_env.environment = environment(profile)


## Тёплый ключевой свет + холодный fill без теней: тени читаются как сине-бирюзовые.
static func apply_lights(root: Node, profile: String) -> void:
	var p := _profile(profile)
	var sun := root.find_child("Sun", true, false) as DirectionalLight3D
	if sun != null:
		sun.light_color = p["sun_color"]
		sun.light_energy = p["sun_energy"]
		sun.shadow_enabled = false
		sun.light_specular = 0.25
	var fill := root.find_child("Fill", true, false) as DirectionalLight3D
	if fill == null and root is Node3D:
		fill = DirectionalLight3D.new()
		fill.name = "Fill"
		fill.rotation_degrees = Vector3(-38.0, 142.0, 0.0)
		root.add_child(fill)
	if fill != null:
		fill.visible = true
		fill.light_color = p.get("fill_color", Color(0.45, 0.62, 0.88))
		fill.light_energy = p.get("fill_energy", 0.38)
		fill.shadow_enabled = false
		fill.light_specular = 0.0


# --- БАЗОВЫЕ МАТЕРИАЛЫ АРЕНЫ -------------------------------------------------

static func apply_base_style(arena_root: Node, profile: String) -> void:
	if arena_root == null:
		return
	var ground := arena_root.find_child("Ground", true, false)
	if ground != null:
		var ground_mesh := ground.get_node_or_null("Mesh") as MeshInstance3D
		if ground_mesh != null:
			ground_mesh.material_override = ground_material(profile)
	for wall_name in ["WallNorth", "WallSouth", "WallEast", "WallWest"]:
		var wall := arena_root.find_child(wall_name, true, false)
		if wall == null:
			continue
		var wall_mesh := wall.get_node_or_null("Mesh") as MeshInstance3D
		if wall_mesh != null:
			wall_mesh.material_override = wall_material(profile)
	for i in range(1, 5):
		var cover := arena_root.find_child("Cover%d" % i, true, false)
		if cover == null:
			continue
		var cover_mesh := cover.get_node_or_null("Mesh") as MeshInstance3D
		if cover_mesh != null:
			cover_mesh.material_override = cover_material(profile)


# --- ДЕКОР АРЕНЫ -------------------------------------------------------------

static func build_arena_decor(parent: Node3D, mission_id := "") -> void:
	if parent == null or parent.has_node("EnvDecor"):
		return
	var root := Node3D.new()
	root.name = "EnvDecor"
	parent.add_child(root)

	var p := _profile("arena")
	var rune: Color = p["rune"]
	match mission_id:
		"ritual":
			rune = Color(0.72, 0.36, 0.95)
		"oracle":
			rune = Color(0.78, 0.44, 0.92)
		"colossus":
			rune = Color(0.42, 0.68, 1.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = ARENA_SEED

	_arena_ground(root, p, rng, rune)
	_arena_walls(root, p, rng, rune)
	_arena_props(root, p, rng, rune)
	_arena_backdrop(root, p, rng)
	_arena_atmosphere(root, p, rng)


static func _arena_ground(root: Node3D, p: Dictionary, rng: RandomNumberGenerator, rune: Color) -> void:
	var road := road_material("arena")
	_mesh_node(root, "Road", box(Vector3(39.4, 0.02, 4.6)), road, Vector3(0.0, 0.0, 0.0))
	_mesh_node(root, "Plaza", cylinder(5.6, 5.6, 0.018, 32), plaza_material("arena"), Vector3(0.0, -0.004, 0.0))

	var rune_ring := Fx.ring_node(4.9, Color(rune.r, rune.g, rune.b, 0.30))
	root.add_child(rune_ring)
	rune_ring.position = Vector3(0.0, 0.032, 0.0)
	rune_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Одно аддитивное кольцо энергии поверх рунного круга (1 draw call).
	_magic_ring(root, "RuneEnergy", 10.6, rune, Vector3(0.0, 0.036, 0.0), 0.92)

	var glyph_transforms: Array = []
	for i in 14:
		var ang := TAU * float(i) / 14.0
		var glyph_pos := Vector3(cos(ang) * 4.35, 0.026, sin(ang) * 4.35)
		var basis := Basis(Vector3.UP, -ang)
		glyph_transforms.append(Transform3D(basis, glyph_pos))
	_multi(root, "Runes", box(Vector3(0.16, 0.02, 0.5)), rune_material(rune, 1.3, 0.55), glyph_transforms)

	var cracks: Array = []
	var crack_colors: Array = []
	for i in 18:
		var ang := rng.randf_range(0.0, TAU)
		var dist := rng.randf_range(2.0, 18.5)
		var pos := Vector3(cos(ang) * dist, 0.024, sin(ang) * dist * 0.55)
		if absf(pos.z) < 2.6:
			pos.z += 3.4
		cracks.append(_transform(pos, rng.randf_range(0.0, TAU), rng.randf_range(0.6, 1.7)))
		crack_colors.append(Color(0.05, 0.05, 0.06, 0.55))
	_multi(root, "Cracks", box(Vector3(1.7, 0.012, 0.075)), emissive(Color(0.04, 0.04, 0.05), 0.0, 0.55), cracks, crack_colors)

	var pebbles: Array = []
	var pebble_colors: Array = []
	for i in 90:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var x := side * rng.randf_range(7.5, 19.2)
		var z := rng.randf_range(-11.2, 11.2)
		pebbles.append(_transform(Vector3(x, 0.03, z), rng.randf_range(0.0, TAU), rng.randf_range(0.06, 0.28)))
		var g := rng.randf_range(0.28, 0.55)
		pebble_colors.append(Color(g, g * 0.98, g * 0.86))
	_multi(root, "Pebbles", sphere(1.0, 2.0, 6, 3), _vertex_mat(Color(0.42, 0.44, 0.40), "arena", "stone", 0.28, 0.90), pebbles, pebble_colors)

	var grass: Array = []
	var grass_colors: Array = []
	for i in 230:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var x := side * rng.randf_range(9.0, 19.4)
		var z := rng.randf_range(-11.4, 11.4)
		# Не засеваем центральную дорожку.
		if absf(z) < 2.9:
			z = (3.0 + rng.randf_range(0.0, 8.2)) * (1.0 if rng.randf() < 0.5 else -1.0)
		grass.append(_transform(Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.7, 1.35)))
		var shade := rng.randf_range(0.72, 1.08)
		grass_colors.append(Color(shade * 0.96, shade * 1.18, shade * 0.74))
	_pond_reeds("arena", rng, grass, grass_colors, 12)
	_multi(root, "Grass", tuft_mesh(), foliage_material("arena"), grass, grass_colors)

	var lanes: Array = []
	for z in [-6.2, 6.2]:
		lanes.append(_transform(Vector3(0.0, 0.006, float(z)), 0.0, 1.0))
	_multi(root, "SideLanes", box(Vector3(34.0, 0.012, 2.0)), emissive(Color(0.10, 0.12, 0.11, 0.55), 0.0, 0.55), lanes)

	_add_pond(root, "arena")
	_ruin_dressing(root, "arena", rng, 5.6, true)


static func _arena_walls(root: Node3D, p: Dictionary, rng: RandomNumberGenerator, rune: Color) -> void:
	var stone := wall_material("arena")
	var metal := metal_material("arena")

	var merlons: Array = []
	for i in 16:
		var x := -19.5 + float(i) * 2.6
		merlons.append(_transform(Vector3(x, 2.3, -12.5), 0.0, 1.0))
		merlons.append(_transform(Vector3(x, 2.3, 12.5), 0.0, 1.0))
	for i in 10:
		var z := -11.7 + float(i) * 2.6
		merlons.append(_transform(Vector3(-20.5, 2.3, z), 0.0, 1.0))
		merlons.append(_transform(Vector3(20.5, 2.3, z), 0.0, 1.0))
	_multi(root, "Merlons", box(Vector3(1.35, 0.6, 0.9)), stone, merlons)

	var columns: Array = []
	var column_colors: Array = []
	var spots := [
		Vector3(-21.0, 0.0, -13.0), Vector3(21.0, 0.0, -13.0),
		Vector3(-21.0, 0.0, 13.0), Vector3(21.0, 0.0, 13.0),
		Vector3(-21.0, 0.0, -6.4), Vector3(-21.0, 0.0, 6.4),
		Vector3(21.0, 0.0, -6.4), Vector3(21.0, 0.0, 6.4),
		Vector3(-9.0, 0.0, -13.0), Vector3(9.0, 0.0, -13.0),
		# Внутренние обломки: видны сразу и задают масштаб арены.
		Vector3(-8.8, 0.0, -7.4), Vector3(8.8, 0.0, -7.4),
	]
	for i in spots.size():
		var s := rng.randf_range(0.85, 1.15)
		if i >= 10:
			s = rng.randf_range(0.72, 0.82)
		columns.append(_transform(spots[i], rng.randf_range(-0.18, 0.18), s))
		var g := rng.randf_range(0.55, 0.75)
		column_colors.append(Color(g, g * 0.98, g * 0.9))
	_multi(root, "Columns", column_mesh(), _vertex_mat(Color(0.66, 0.68, 0.64), "arena", "stone", 0.34, 0.22), columns, column_colors)

	# Знамёна: сине-бирюзовые у союзников, багровые у врагов.
	var cloth_xforms: Array = []
	var cloth_colors: Array = []
	var pole_xforms: Array = []
	var banner_spots := [
		[Vector3(-14.0, 1.25, -11.86), 0.0, Color(0.16, 0.36, 0.55)],
		[Vector3(-8.0, 1.25, -11.86), 0.0, Color(0.20, 0.46, 0.66)],
		[Vector3(8.0, 1.25, -11.86), 0.0, Color(0.55, 0.12, 0.14)],
		[Vector3(14.0, 1.25, -11.86), 0.0, Color(0.66, 0.15, 0.17)],
		[Vector3(-9.0, 1.25, 11.86), PI, Color(0.16, 0.36, 0.55)],
		[Vector3(9.0, 1.25, 11.86), PI, Color(0.55, 0.12, 0.14)],
	]
	for b in banner_spots:
		var pos: Vector3 = b[0]
		cloth_xforms.append(Transform3D(Basis(Vector3.UP, float(b[1])), pos))
		cloth_colors.append(b[2])
		pole_xforms.append(Transform3D(Basis(), pos + Vector3(0.0, 0.10, 0.05)))
	_multi(root, "Banners", banner_mesh(), cloth_material(), cloth_xforms, cloth_colors)
	_multi(root, "BannerPoles", banner_pole_mesh(), wood_material(), pole_xforms)

	# Факелы: 4 на северной стене, свет у двух центральных.
	# Держатели и пламя — по одному MultiMesh, чтобы не плодить draw calls.
	var torch_spots := [
		[Vector3(-14.0, 0.0, -11.72), 0.0, false],
		[Vector3(-7.0, 0.0, -11.72), 0.0, true],
		[Vector3(7.0, 0.0, -11.72), 0.0, true],
		[Vector3(14.0, 0.0, -11.72), 0.0, false],
	]
	var sconce_xforms: Array = []
	var flame_xforms: Array = []
	for t in torch_spots:
		var torch_pos: Vector3 = t[0]
		sconce_xforms.append(_transform(torch_pos, float(t[1]), 1.0))
		flame_xforms.append(_transform(torch_pos + Vector3(0.0, 2.46, 0.42), 0.0, 1.0))
		if bool(t[2]):
			var flicker := PropFlicker.new()
			root.add_child(flicker)
			flicker.position = torch_pos + Vector3(0.0, 2.55, 0.52)
			var light := OmniLight3D.new()
			light.light_color = p["fire"]
			light.light_energy = 1.45
			light.omni_range = 6.2
			light.omni_attenuation = 1.35
			light.shadow_enabled = false
			flicker.add_child(light)
			flicker.light = light
			flicker.base_energy = 1.45
	_multi(root, "TorchSconces", sconce_mesh(), metal, sconce_xforms)
	_multi(root, "TorchFlames", sphere(0.15, 0.34, 7, 4), emissive(p["fire"], 1.8, 0.95), flame_xforms)

	# Жаровни: только эмиссивные угли, без источников света.
	var brazier_spots := [Vector3(-10.5, 0.0, -7.0), Vector3(10.5, 0.0, -7.0)]
	var brazier_xforms: Array = []
	var coal_xforms: Array = []
	for b in brazier_spots:
		brazier_xforms.append(_transform(b, 0.0, 1.0))
		coal_xforms.append(_transform(b + Vector3(0.0, 1.02, 0.0), 0.0, 1.0))
	_multi(root, "Braziers", brazier_mesh(), metal, brazier_xforms)
	_multi(root, "Coals", sphere(0.34, 0.22, 6, 3), emissive(p["fire"], 1.6, 0.9), coal_xforms)

	_sparks(root, brazier_spots[0] + Vector3(0.0, 1.0, 0.0), p["fire"], 16)
	_sparks(root, brazier_spots[1] + Vector3(0.0, 1.0, 0.0), p["fire"], 16)

	# Рунические обелиски-указатели у входа.
	var obelisks: Array = []
	var obelisk_colors: Array = []
	var rune_rings: Array = []
	var obelisk_spots := [Vector3(-17.5, 0.0, 10.6), Vector3(17.5, 0.0, 10.6)]
	for pos in obelisk_spots:
		obelisks.append(_transform(pos, 0.2, 0.9))
		obelisk_colors.append(Color(0.64, 0.66, 0.68))
		rune_rings.append(_transform(pos + Vector3(0.0, 1.15, 0.0), 0.0, 0.72))
	_multi(root, "Obelisks", obelisk_mesh(), runed_stone_material("arena"), obelisks, obelisk_colors)
	_multi(root, "ObeliskRunes", Fx.torus_mesh(1.0), rune_material(rune, 1.0, 0.7), rune_rings)
	_obelisk_energy(root, obelisk_spots, rune, 0.035, 2.20)


static func _arena_props(root: Node3D, p: Dictionary, rng: RandomNumberGenerator, rune: Color) -> void:
	var stone := cover_material("arena")
	var wood := wood_material()

	var crate_spots := [
		Vector3(-18.0, 0.0, 7.6), Vector3(-17.1, 0.0, 8.5),
		Vector3(18.0, 0.0, -7.4), Vector3(17.2, 0.0, -8.4),
		Vector3(-16.9, 0.0, -8.9), Vector3(18.0, 0.0, 8.9),
	]
	var crate_xforms: Array = []
	for pos in crate_spots:
		crate_xforms.append(_transform(pos, rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.1)))
	_multi(root, "Crates", crate_mesh(), wood, crate_xforms)

	var barrel_spots := [
		Vector3(-17.4, 0.0, 6.2), Vector3(17.6, 0.0, -6.0),
		Vector3(17.0, 0.0, 8.3), Vector3(-17.8, 0.0, -7.0),
	]
	var barrel_xforms: Array = []
	for pos in barrel_spots:
		barrel_xforms.append(_transform(pos, rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.15)))
	_multi(root, "Barrels", barrel_mesh(), wood, barrel_xforms)

	var drums: Array = []
	for i in 5:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var pos := Vector3(side * rng.randf_range(13.0, 19.0), 0.42, rng.randf_range(-10.5, 10.5))
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.BACK, PI * 0.5)
		drums.append(Transform3D(basis.scaled(Vector3(0.85, 0.85, 0.85)), pos))
	for pos in [Vector3(-8.6, 0.42, -4.6), Vector3(8.6, 0.42, -4.6)]:
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.BACK, PI * 0.5)
		drums.append(Transform3D(basis.scaled(Vector3(0.8, 0.8, 0.8)), pos))
	_multi(root, "FallenDrums", drum_mesh(), stone, drums)

	# Валуны внутри — у самых стен, чтобы не мешать проходам.
	var rocks: Array = []
	var rock_colors: Array = []
	var rock_spots := [
		Vector3(-19.0, 0.2, 4.2), Vector3(19.1, 0.2, -4.4),
		Vector3(-18.8, 0.2, -3.0), Vector3(18.9, 0.2, 3.4),
	]
	for pos in rock_spots:
		rocks.append(_transform(pos, rng.randf_range(0.0, TAU), rng.randf_range(0.35, 0.62)))
		var g := rng.randf_range(0.50, 0.70)
		rock_colors.append(Color(g, g, g * 0.92))
	_pond_stones("arena", rng, rocks, rock_colors, 7)
	_multi(root, "Boulders", sphere(1.0, 1.7, 7, 4), _vertex_mat(Color(0.50, 0.52, 0.48)), rocks, rock_colors)

	# Кожаные мешки у ящиков: тёплый акцент рядом с деревом.
	_add_sacks(root, "arena", rng, [
		Vector3(-16.4, 0.0, 6.9), Vector3(-16.9, 0.0, 7.8),
		Vector3(17.4, 0.0, -6.9), Vector3(18.3, 0.0, 7.6),
		Vector3(-17.2, 0.0, -7.8),
	])

	# Кристаллы у знамён: эмиссивные осколки, без света.
	var shards: Array = []
	var shard_colors: Array = []
	for pos in [Vector3(-15.9, 0.9, 9.4), Vector3(15.9, 0.9, 9.4), Vector3(-15.6, 0.9, -9.2), Vector3(15.6, 0.9, -9.2)]:
		shards.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(0.22, 0.9, 0.22)), pos))
		shard_colors.append(Color(rune.r, rune.g, rune.b, 0.85))
	_multi(root, "Shards", box(Vector3(1.0, 2.0, 1.0)), emissive(rune, 0.8, 0.82), shards, shard_colors)


static func _arena_backdrop(root: Node3D, p: Dictionary, rng: RandomNumberGenerator) -> void:
	var tree_xforms: Array = []
	var tree_colors: Array = []
	var canopy_xforms: Array = []
	var canopy_colors: Array = []
	for i in 12:
		var x := rng.randf_range(-26.0, 26.0)
		var z := rng.randf_range(-24.0, -14.0)
		var tf := _transform(Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 1.9))
		tree_xforms.append(tf)
		canopy_xforms.append(tf)
		var g := rng.randf_range(0.22, 0.34)
		tree_colors.append(Color(g, g * 0.9, g * 0.8))
		var c := rng.randf_range(0.55, 0.85)
		canopy_colors.append(Color(c * 0.62, c * 0.92, c * 0.45))
	for i in 6:
		var side := 1.0 if i % 2 == 0 else -1.0
		var x := side * rng.randf_range(23.0, 30.0)
		var z := rng.randf_range(-12.0, 10.0)
		var tf2 := _transform(Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.5))
		tree_xforms.append(tf2)
		canopy_xforms.append(tf2)
		var g2 := rng.randf_range(0.20, 0.31)
		tree_colors.append(Color(g2, g2 * 0.9, g2 * 0.8))
		var c2 := rng.randf_range(0.50, 0.78)
		canopy_colors.append(Color(c2 * 0.62, c2 * 0.92, c2 * 0.45))
	# Пара сухих деревьев внутри арены, у стен: без кроны.
	for pos in [Vector3(-17.6, 0.0, -9.4), Vector3(17.7, 0.0, 9.6)]:
		tree_xforms.append(_transform(pos, rng.randf_range(0.0, TAU), 0.75))
		tree_colors.append(Color(0.24, 0.22, 0.19))
	_multi(root, "DeadTrees", tree_mesh(), bark_material(), tree_xforms, tree_colors)
	_multi(root, "TreeCanopy", canopy_mesh(), foliage_material("arena", true), canopy_xforms, canopy_colors)

	var rocks: Array = []
	var rock_colors: Array = []
	for i in 14:
		var x := rng.randf_range(-30.0, 30.0)
		var z := rng.randf_range(-27.0, -14.0)
		rocks.append(_transform(Vector3(x, 0.4, z), rng.randf_range(0.0, TAU), rng.randf_range(1.0, 3.2)))
		var g := rng.randf_range(0.18, 0.30)
		rock_colors.append(Color(g, g * 0.97, g * 0.9))
	for i in 6:
		var side := 1.0 if i % 2 == 0 else -1.0
		rocks.append(_transform(Vector3(side * rng.randf_range(23.0, 29.0), 0.4, rng.randf_range(-12.0, 11.0)), rng.randf_range(0.0, TAU), rng.randf_range(0.9, 2.2)))
		var g2 := rng.randf_range(0.18, 0.28)
		rock_colors.append(Color(g2, g2 * 0.97, g2 * 0.9))
	_multi(root, "BackdropRocks", sphere(1.0, 1.7, 7, 4), _vertex_mat(Color(0.30, 0.32, 0.30)), rocks, rock_colors)

	var ruin_walls: Array = []
	for i in 5:
		var x := -24.0 + float(i) * 12.0
		ruin_walls.append(Transform3D(
			Basis(Vector3.UP, rng.randf_range(-0.25, 0.25)).scaled(Vector3(
				rng.randf_range(0.9, 1.2), rng.randf_range(0.7, 1.4), rng.randf_range(0.9, 1.2))),
			Vector3(x, 1.2, -26.0)
		))
	_multi(root, "DistantRuins", ruin_arch_mesh(), cover_material("arena"), ruin_walls)


static func _arena_atmosphere(root: Node3D, p: Dictionary, _rng: RandomNumberGenerator) -> void:
	_ash(root, 110)
	_dust(root, 28)
	# Всего частиц: 110 + 28 + 32 искры = 170 (<200).


# --- ДЕКОР ХАБА --------------------------------------------------------------

static func build_hub(parent: Node3D, region: String, gate_pos := Vector3(0.0, 0.0, -11.0)) -> void:
	if parent == null or parent.has_node("HubDecor"):
		return
	var root := Node3D.new()
	root.name = "HubDecor"
	parent.add_child(root)
	var p := _profile(region)
	var rng := RandomNumberGenerator.new()
	rng.seed = ARENA_SEED + (7 if region == "camp" else 23)

	var plaza := plaza_material(region)
	_mesh_node(root, "Plaza", cylinder(4.6, 4.6, 0.02, 32), plaza, Vector3(0.0, -0.004, 0.0))
	_mesh_node(root, "GatePlaza", cylinder(2.4, 2.4, 0.02, 24), plaza, Vector3(gate_pos.x, -0.004, gate_pos.z + 1.2))
	_mesh_node(root, "Path", box(Vector3(3.0, 0.02, 9.0)), plaza, Vector3(0.0, 0.0, gate_pos.z * 0.5 + 1.6))
	_add_pond(root, region)

	var rune: Color = p["rune"]
	var stone := wall_material(region)
	var dark_stone := cover_material(region)

	if region == "camp":
		_camp_layout(root, p, rng, rune, gate_pos, region)
	else:
		_ruins_layout(root, p, rng, rune, stone, dark_stone, gate_pos, region)

	# Ворота: аддитивное кольцо вокруг портала и два тканевых вымпела (2 DC).
	var gate_energy := magic_material(p["fire"], 0.90, "gate")
	_multi(root, "GateEnergy", quad(Vector2(3.5, 3.3)), gate_energy,
		[Transform3D(Basis(), gate_pos + Vector3(0.0, 1.40, 0.05))])
	var gate_banners: Array = []
	var gate_banner_colors: Array = []
	var gate_tint := Color(0.28, 0.48, 0.70) if region == "camp" else Color(0.56, 0.32, 0.72)
	for side in [-1.0, 1.0]:
		gate_banners.append(Transform3D(
			Basis().scaled(Vector3(0.58, 0.72, 1.0)),
			gate_pos + Vector3(side * 1.62, 2.02, 0.45)))
		gate_banner_colors.append(gate_tint)
	_multi(root, "GateBanners", banner_mesh(), cloth_material(region), gate_banners, gate_banner_colors)

	# Общие силуэты за стенами: сухие деревья и валуны.
	var tree_xforms: Array = []
	var tree_colors: Array = []
	var canopy_xforms: Array = []
	var canopy_colors: Array = []
	for i in 12:
		var x := rng.randf_range(-26.0, 26.0)
		var z := rng.randf_range(-24.0, -14.0)
		var tf := _transform(Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.8))
		tree_xforms.append(tf)
		canopy_xforms.append(tf)
		var g := rng.randf_range(0.21, 0.32)
		tree_colors.append(Color(g, g * 0.92, g * 0.82))
		var c := rng.randf_range(0.52, 0.82)
		canopy_colors.append(Color(c * 0.62, c * 0.92, c * 0.46))
	for i in 6:
		var side := 1.0 if i % 2 == 0 else -1.0
		var tf2 := _transform(Vector3(side * rng.randf_range(23.0, 30.0), 0.0, rng.randf_range(-11.0, 10.0)), rng.randf_range(0.0, TAU), rng.randf_range(0.7, 1.5))
		tree_xforms.append(tf2)
		canopy_xforms.append(tf2)
		var g2 := rng.randf_range(0.20, 0.30)
		tree_colors.append(Color(g2, g2 * 0.92, g2 * 0.82))
		var c2 := rng.randf_range(0.48, 0.75)
		canopy_colors.append(Color(c2 * 0.62, c2 * 0.92, c2 * 0.46))
	_multi(root, "DeadTrees", tree_mesh(), bark_material(region), tree_xforms, tree_colors)
	_multi(root, "TreeCanopy", canopy_mesh(), foliage_material(region, true), canopy_xforms, canopy_colors)

	var rocks: Array = []
	var rock_colors: Array = []
	for i in 14:
		var x := rng.randf_range(-30.0, 30.0)
		var z := rng.randf_range(-30.0, -18.0)
		rocks.append(_transform(Vector3(x, 0.4, z), rng.randf_range(0.0, TAU), rng.randf_range(0.7, 1.7)))
		var g := rng.randf_range(0.18, 0.30)
		rock_colors.append(Color(g, g * 0.97, g * 0.9))
	for i in 8:
		var side := 1.0 if i % 2 == 0 else -1.0
		rocks.append(_transform(Vector3(side * rng.randf_range(18.5, 20.0), 0.2, rng.randf_range(-10.0, 10.0)), rng.randf_range(0.0, TAU), rng.randf_range(0.25, 0.55)))
		var g2 := rng.randf_range(0.70, 0.95)
		rock_colors.append(Color(g2, g2 * 0.97, g2 * 0.9))
	_pond_stones(region, rng, rocks, rock_colors, 7)
	_multi(root, "Rocks", sphere(1.0, 1.7, 7, 4), _vertex_mat(Color(0.45, 0.47, 0.44), region), rocks, rock_colors)

	var grass: Array = []
	var grass_colors: Array = []
	for i in 170:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var x := side * rng.randf_range(9.0, 19.4)
		var z := rng.randf_range(-11.2, 11.2)
		grass.append(_transform(Vector3(x, 0.0, z), rng.randf_range(0.0, TAU), rng.randf_range(0.6, 1.2)))
		var shade := rng.randf_range(0.72, 1.08)
		grass_colors.append(Color(shade * 0.96, shade * 1.18, shade * 0.74))
	_pond_reeds(region, rng, grass, grass_colors, 12)
	_multi(root, "Grass", tuft_mesh(), foliage_material(region), grass, grass_colors)

	_ruin_dressing(root, region, rng, 4.6, true)
	_camp_atmosphere(root, p, region)


static func _camp_layout(root: Node3D, p: Dictionary, rng: RandomNumberGenerator, rune: Color, gate_pos: Vector3, region := "camp") -> void:
	# Каменный круг у костра.
	var ring_stones: Array = []
	var ring_colors: Array = []
	for i in 9:
		var ang := TAU * float(i) / 9.0
		ring_stones.append(_transform(Vector3(cos(ang) * 1.45, 0.12, sin(ang) * 1.45), ang, rng.randf_range(0.28, 0.4)))
		var g := rng.randf_range(0.22, 0.32)
		ring_colors.append(Color(g, g, g * 0.9))
	_multi(root, "FireRing", sphere(1.0, 1.6, 6, 3), _vertex_mat(Color(0.45, 0.45, 0.42), region, "stone", 0.32, 0.60), ring_stones, ring_colors)

	add_campfire(root, Vector3.ZERO, "camp")
	var shrine_pos := Vector3(8.6, 0.0, 3.6)
	_bb_prop(root, "res://assets_src/models/props/shrine_lantern.bbmodel", shrine_pos, 0.55, 0.9)
	bb_glow(root, shrine_pos, p["fire"], 1.95, 0.72, 5.0, 0.95)

	var tents: Array = []
	var tent_colors: Array = []
	var tent_spots := [
		[Vector3(-15.8, 0.0, 7.2), 0.5, Color(0.62, 0.52, 0.39)],
		[Vector3(15.8, 0.0, 7.2), -0.5, Color(0.56, 0.48, 0.38)],
		[Vector3(-16.2, 0.0, -5.0), 1.0, Color(0.54, 0.47, 0.37)],
		[Vector3(16.2, 0.0, -5.4), -1.0, Color(0.50, 0.44, 0.36)],
	]
	for t in tent_spots:
		var tent_pos: Vector3 = t[0]
		tents.append(_transform(tent_pos, float(t[1]), rng.randf_range(0.9, 1.1)))
		tent_colors.append(t[2])
	_multi(root, "Tents", tent_mesh(), cloth_material(region), tents, tent_colors)

	var crates: Array = []
	var crate_spots := [Vector3(-10.2, 0.0, 7.2), Vector3(-9.4, 0.0, 6.5), Vector3(10.4, 0.0, 6.8), Vector3(11.2, 0.0, 7.6), Vector3(-14.4, 0.0, 6.3)]
	for pos in crate_spots:
		crates.append(_transform(pos, rng.randf_range(0.0, TAU), rng.randf_range(0.8, 1.0)))
	_multi(root, "Crates", crate_mesh(), wood_material(region), crates)

	var barrels: Array = []
	for pos in [Vector3(-11.8, 0.0, 6.8), Vector3(11.0, 0.0, 8.0), Vector3(-14.2, 0.0, -3.2), Vector3(14.3, 0.0, -3.6)]:
		barrels.append(_transform(pos, rng.randf_range(0.0, TAU), rng.randf_range(0.85, 1.1)))
	_multi(root, "Barrels", barrel_mesh(), wood_material(region), barrels)

	# Обелиски с рунами по краям площадки.
	var obelisks: Array = []
	var obelisk_colors: Array = []
	var obelisk_rings: Array = []
	var obelisk_spots := [Vector3(-16.0, 0.0, 1.0), Vector3(16.0, 0.0, 1.0), Vector3(-16.0, 0.0, -8.0), Vector3(16.0, 0.0, -8.0)]
	for pos in obelisk_spots:
		obelisks.append(_transform(pos, rng.randf_range(-0.2, 0.2), 0.95))
		obelisk_colors.append(Color(0.64, 0.65, 0.65))
		obelisk_rings.append(_transform(pos + Vector3(0.0, 1.25, 0.0), 0.0, 0.74))
	_multi(root, "Obelisks", obelisk_mesh(), runed_stone_material(region), obelisks, obelisk_colors)
	_multi(root, "ObeliskRunes", Fx.torus_mesh(1.0), rune_material(rune, 1.0, 0.72), obelisk_rings)
	_obelisk_energy(root, obelisk_spots, rune, 0.035, 2.20)
	_add_sacks(root, region, rng, [
		Vector3(-9.2, 0.0, 7.8), Vector3(-10.0, 0.0, 6.2),
		Vector3(10.9, 0.0, 7.1), Vector3(11.8, 0.0, 7.9),
		Vector3(-13.6, 0.0, 5.6), Vector3(14.0, 0.0, -2.6),
	])

	# Фонари: свет только у ворот (второй OmniLight3D сцены).
	add_lantern(root, gate_pos + Vector3(-3.2, 0.0, 0.7), p["fire"], true)
	add_lantern(root, gate_pos + Vector3(3.2, 0.0, 0.7), p["fire"], false)
	add_lantern(root, Vector3(-3.6, 0.0, 9.4), p["fire"], false)
	add_lantern(root, Vector3(3.6, 0.0, 9.4), p["fire"], false)

	# Кристаллы-осколки: эмиссия, без света.
	var shards: Array = []
	var shard_colors: Array = []
	for i in 4:
		var pos := Vector3(-18.2 + float(i % 2) * 36.4, 1.0, 9.0 if i < 2 else -6.0)
		shards.append(Transform3D(Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(0.28, 1.0, 0.28)), pos))
		shard_colors.append(Color(rune.r, rune.g, rune.b, 0.9))
	_multi(root, "Shards", box(Vector3(1.0, 2.0, 1.0)), emissive(rune, 0.9, 0.85), shards, shard_colors)


static func _ruins_layout(root: Node3D, p: Dictionary, rng: RandomNumberGenerator, rune: Color, stone: ShaderMaterial, dark_stone: ShaderMaterial, gate_pos: Vector3, region := "ruins") -> void:
	# Алтарь: ступени + рунная столешница (2 draw calls, как и раньше).
	var altar_base := _merge([
		[box(Vector3(2.40, 0.35, 2.40)), Transform3D(Basis(), Vector3(0.0, 0.18, 0.0))],
		[box(Vector3(2.82, 0.14, 2.82)), Transform3D(Basis(), Vector3(0.0, 0.07, 0.0))],
		[box(Vector3(2.10, 0.16, 2.10)), Transform3D(Basis(Vector3.UP, 0.06), Vector3(0.0, 0.43, 0.0))],
	])
	var altar := _mesh_node(root, "Altar", altar_base, dark_stone, Vector3.ZERO)
	var altar_top := _merge([
		[box(Vector3(1.65, 0.10, 1.65)), Transform3D(Basis(), Vector3(0.0, 0.56, 0.0))],
		[box(Vector3(1.88, 0.07, 1.88)), Transform3D(Basis(), Vector3(0.0, 0.49, 0.0))],
	])
	altar.add_child(_make_mesh(altar_top, runed_stone_material(region), Vector3.ZERO))
	var altar_fire := Node3D.new()
	altar_fire.name = "AltarFire"
	root.add_child(altar_fire)
	altar_fire.position = Vector3(0.0, 0.75, 0.0)
	var flicker := PropFlicker.new()
	flicker.name = "Flicker"
	altar_fire.add_child(flicker)
	var flame := MeshInstance3D.new()
	flame.mesh = sphere(0.42, 1.0, 8, 4)
	flame.material_override = emissive(p["fire"], 1.5, 0.9)
	flame.position = Vector3(0.0, 0.35, 0.0)
	flicker.add_child(flame)
	flicker.flames.append(flame)
	flicker.base_scales.append(Vector3.ONE)
	var light := OmniLight3D.new()
	light.light_color = p["fire"]
	light.light_energy = 1.7
	light.omni_range = 6.5
	light.omni_attenuation = 1.3
	light.shadow_enabled = false
	light.position = Vector3(0.0, 0.7, 0.0)
	flicker.add_child(light)
	flicker.light = light
	flicker.base_energy = 1.7

	_magic_ring(root, "AltarEnergy", 4.2, rune, Vector3(0.0, 0.04, 0.0), 0.90)

	# Обломки колонн и наклонённые обелиски.
	var columns: Array = []
	var column_colors: Array = []
	for i in 10:
		var ang := TAU * float(i) / 10.0 + 0.3
		var dist := rng.randf_range(9.0, 17.5)
		var pos := Vector3(cos(ang) * dist, 0.0, sin(ang) * dist * 0.62)
		if pos.length() < 4.0:
			continue
		if absf(pos.x) < 4.2 and pos.z < -6.0:
			continue
		if _near_pond(region, pos, 1.4):
			continue
		var lean := rng.randf_range(-0.35, 0.35)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.RIGHT, lean)
		var s := rng.randf_range(0.75, 1.15)
		columns.append(Transform3D(basis.scaled(Vector3(s, s, s)), pos))
		var g := rng.randf_range(0.55, 0.8)
		column_colors.append(Color(g, g, g * 1.02))
	_multi(root, "BrokenColumns", column_mesh(), _vertex_mat(Color(0.46, 0.47, 0.5), region, "stone", 0.36, 0.22), columns, column_colors)

	var drums: Array = []
	for i in 7:
		var sx := 1.0 if rng.randf() < 0.5 else -1.0
		var sz := 1.0 if rng.randf() < 0.5 else -1.0
		var pos := Vector3(sx * rng.randf_range(7.0, 17.0), 0.4, sz * rng.randf_range(5.5, 10.5))
		if _near_pond(region, pos, 1.2):
			continue
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)) * Basis(Vector3.BACK, PI * 0.5)
		drums.append(Transform3D(basis.scaled(Vector3(0.9, 0.9, 0.9)), pos))
	_multi(root, "FallenDrums", drum_mesh(), stone, drums)

	var obelisks: Array = []
	var obelisk_colors: Array = []
	var obelisk_rings: Array = []
	var obelisk_spots := [Vector3(-15.5, 0.0, 4.0), Vector3(15.5, 0.0, 4.0), Vector3(-15.5, 0.0, -7.0), Vector3(15.5, 0.0, -7.0)]
	for pos in obelisk_spots:
		obelisks.append(_transform(pos, rng.randf_range(-0.25, 0.25), 1.0))
		obelisk_colors.append(Color(0.64, 0.64, 0.68))
		obelisk_rings.append(_transform(pos + Vector3(0.0, 1.3, 0.0), 0.0, 0.75))
	_multi(root, "Obelisks", obelisk_mesh(), runed_stone_material(region), obelisks, obelisk_colors)
	_multi(root, "ObeliskRunes", Fx.torus_mesh(1.0), rune_material(rune, 1.1, 0.75), obelisk_rings)
	_obelisk_energy(root, obelisk_spots, rune, 0.035, 2.20)

	# Один фонарь у ворот (акцентный свет).
	add_lantern(root, gate_pos + Vector3(-3.2, 0.0, 0.7), rune, true)
	add_lantern(root, gate_pos + Vector3(3.2, 0.0, 0.7), rune, false)

	_sparks(root, Vector3(0.0, 1.2, 0.0), p["fire"], 18)
	_mist(root, 24)


static func _camp_atmosphere(root: Node3D, p: Dictionary, region: String) -> void:
	if region == "camp":
		_fireflies(root, Vector3(0.0, 1.5, -2.0), Color(1.0, 0.78, 0.35), 24)


# --- ОГОНЬ, ФОНАРИ, ПОРТАЛ ---------------------------------------------------

static func add_campfire(parent: Node3D, pos: Vector3, region := "camp") -> Node3D:
	var p := _profile(region)
	var root := Node3D.new()
	root.name = "Campfire"
	parent.add_child(root)
	root.position = pos

	var logs: Array = []
	for i in 5:
		var ang := TAU * float(i) / 5.0 + 0.3
		var basis := Basis(Vector3.UP, ang) * Basis(Vector3.BACK, deg_to_rad(64.0))
		logs.append(Transform3D(basis, Vector3(cos(ang) * 0.28, 0.22, sin(ang) * 0.28)))
	_multi(root, "Logs", cylinder(0.11, 0.13, 1.05, 6), wood_material(region), logs)
	# Кованый треножник с котелком: 1 draw call, без источника света.
	_mesh_node(root, "Tripod", tripod_mesh(), metal_material(region), Vector3.ZERO)

	var fire: Color = Color(1.0, 0.56, 0.20) if region == "camp" else p["fire"]
	var flicker := PropFlicker.new()
	flicker.name = "Flicker"
	root.add_child(flicker)
	var sizes := [Vector3(0.55, 0.85, 0.55), Vector3(0.34, 0.62, 0.34), Vector3(0.2, 0.4, 0.2)]
	var mats := [emissive(fire, 1.7, 0.9), emissive(fire.lightened(0.25), 1.9, 0.95), emissive(Color(1.0, 0.92, 0.7), 2.0, 1.0)]
	for i in 3:
		var flame := MeshInstance3D.new()
		flame.name = "Flame"
		flame.mesh = sphere(0.42, 0.9, 8, 4)
		flame.material_override = mats[i]
		flame.position = Vector3(0.0, 0.48 + float(i) * 0.20, 0.0)
		flame.scale = sizes[i]
		root.add_child(flame)
		flicker.flames.append(flame)
		flicker.base_scales.append(sizes[i])

	var light := OmniLight3D.new()
	light.light_color = fire
	light.light_energy = 2.0
	light.omni_range = 7.0
	light.omni_attenuation = 1.25
	light.shadow_enabled = false
	light.position = Vector3(0.0, 1.0, 0.0)
	root.add_child(light)
	flicker.light = light
	flicker.base_energy = 2.0

	_sparks(root, Vector3(0.0, 0.65, 0.0), fire, 26)
	return root


static func add_torch(parent: Node3D, pos: Vector3, color: Color, with_light := false, yaw := 0.0) -> Node3D:
	var root := Node3D.new()
	root.name = "Torch"
	parent.add_child(root)
	root.position = pos
	root.rotation.y = yaw

	var sconce := MeshInstance3D.new()
	sconce.mesh = sconce_mesh()
	sconce.material_override = metal_material("arena")
	sconce.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(sconce)

	var flicker := PropFlicker.new()
	root.add_child(flicker)
	var flame := MeshInstance3D.new()
	flame.mesh = sphere(0.15, 0.34, 7, 4)
	flame.material_override = emissive(color, 1.8, 0.95)
	flame.position = Vector3(0.0, 2.46, 0.42)
	flicker.add_child(flame)
	flicker.flames.append(flame)
	flicker.base_scales.append(Vector3.ONE)

	if with_light:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.45
		light.omni_range = 6.2
		light.omni_attenuation = 1.35
		light.shadow_enabled = false
		light.position = Vector3(0.0, 2.55, 0.52)
		flicker.add_child(light)
		flicker.light = light
		flicker.base_energy = 1.45
	return root


## Тёплое свечение для Blockbench-пропов: аддитивный билборд + OmniLight,
## которые мягко мерцают через PropFlicker. height — высота огня/ядра над pos.
static func bb_glow(parent: Node3D, pos: Vector3, color: Color, height := 1.0, size := 0.65, light_range := 5.0, energy := 1.1) -> Node3D:
	var root := Node3D.new()
	root.name = "BBGlow"
	parent.add_child(root)
	root.position = pos

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = radial_texture(64, color)
	mat.albedo_color = Color(1.0, 1.0, 1.0, 0.42)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED

	var sprite := MeshInstance3D.new()
	sprite.name = "GlowSprite"
	sprite.mesh = quad(Vector2(size, size))
	sprite.material_override = mat
	sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sprite.position.y = height
	root.add_child(sprite)

	var light := OmniLight3D.new()
	light.name = "GlowLight"
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	light.position.y = height
	root.add_child(light)

	var flicker := PropFlicker.new()
	flicker.light = light
	flicker.flames.append(sprite)
	flicker.base_scales.append(sprite.scale)
	flicker.base_energy = energy
	flicker.amplitude = 0.22
	root.add_child(flicker)
	return root


static func add_lantern(parent: Node3D, pos: Vector3, color: Color, with_light := false) -> Node3D:
	var root := Node3D.new()
	root.name = "Lantern"
	parent.add_child(root)
	root.position = pos

	var parts: Array = [
		[box(Vector3(0.12, 2.6, 0.12)), Transform3D(Basis(), Vector3(0.0, 1.3, 0.0))],
		[box(Vector3(0.62, 0.10, 0.12)), Transform3D(Basis(), Vector3(0.22, 2.52, 0.0))],
		[box(Vector3(0.26, 0.34, 0.26)), Transform3D(Basis(), Vector3(0.48, 2.30, 0.0))],
	]
	var post := MeshInstance3D.new()
	post.mesh = _merge(parts)
	post.material_override = wood_material()
	post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(post)

	var glow := MeshInstance3D.new()
	glow.mesh = sphere(0.12, 0.24, 6, 4)
	glow.material_override = emissive(color, 1.7, 0.95)
	glow.position = Vector3(0.48, 2.28, 0.0)
	root.add_child(glow)

	if with_light:
		var light := OmniLight3D.new()
		light.light_color = color
		light.light_energy = 1.1
		light.omni_range = 5.2
		light.omni_attenuation = 1.5
		light.shadow_enabled = false
		light.position = Vector3(0.48, 2.25, 0.0)
		root.add_child(light)
	return root


static func add_portal(parent: Node3D, pos: Vector3, color: Color, width := 3.0, height := 2.5) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Portal"
	mi.mesh = quad(Vector2(width, height))
	mi.material_override = emissive(color, 1.0, 0.24)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.position = pos + Vector3(0.0, height * 0.5 + 0.1, 0.0)
	return mi


# --- ЧАСТИЦЫ ----------------------------------------------------------------

static func _particle_quad(color: Color, size: float, additive := false) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = particle_material(color, additive, 32)
	return q


static func _gradient_fade() -> Gradient:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.15, 0.75, 1.0])
	g.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.0),
		Color(1.0, 1.0, 1.0, 0.9),
		Color(1.0, 1.0, 1.0, 0.7),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	return g


static func _ash(parent: Node3D, amount: int) -> void:
	var cp := CPUParticles3D.new()
	cp.name = "Ash"
	cp.mesh = _particle_quad(Color(0.9, 0.82, 0.72, 0.55), 0.07)
	cp.amount = maxi(2, int(round(float(amount) * Settings.particles)))
	cp.lifetime = 9.0
	cp.preprocess = 6.0
	cp.randomness = 0.7
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(19.0, 2.5, 11.0)
	cp.direction = Vector3(0.18, -1.0, 0.08)
	cp.spread = 32.0
	cp.gravity = Vector3(0.10, -0.10, 0.04)
	cp.initial_velocity_min = 0.2
	cp.initial_velocity_max = 0.6
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.6
	cp.color = Color(0.92, 0.84, 0.72, 0.62)
	cp.color_ramp = _gradient_fade()
	cp.position = Vector3(0.0, 4.5, 0.0)
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cp)


static func _dust(parent: Node3D, amount: int) -> void:
	var cp := CPUParticles3D.new()
	cp.name = "Dust"
	cp.mesh = _particle_quad(Color(0.55, 0.62, 0.62, 0.20), 0.22)
	cp.amount = maxi(2, int(round(float(amount) * Settings.particles)))
	cp.lifetime = 11.0
	cp.preprocess = 5.0
	cp.randomness = 0.8
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(16.0, 0.2, 9.0)
	cp.direction = Vector3(1.0, 0.15, 0.0)
	cp.spread = 25.0
	cp.gravity = Vector3(0.05, 0.02, 0.0)
	cp.initial_velocity_min = 0.08
	cp.initial_velocity_max = 0.25
	cp.scale_amount_min = 1.6
	cp.scale_amount_max = 3.4
	cp.color = Color(0.55, 0.64, 0.64, 0.22)
	cp.color_ramp = _gradient_fade()
	cp.position = Vector3(0.0, 0.3, 0.0)
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cp)


static func _sparks(parent: Node3D, pos: Vector3, color: Color, amount: int) -> void:
	var cp := CPUParticles3D.new()
	cp.name = "Sparks"
	cp.mesh = _particle_quad(Color(color.r, color.g, color.b, 1.0), 0.055, true)
	cp.amount = maxi(2, int(round(float(amount) * Settings.particles)))
	cp.lifetime = 2.2
	cp.preprocess = 1.5
	cp.randomness = 0.8
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	cp.emission_sphere_radius = 0.30
	cp.direction = Vector3(0.0, 1.0, 0.0)
	cp.spread = 28.0
	cp.gravity = Vector3(0.0, -0.9, 0.0)
	cp.initial_velocity_min = 0.8
	cp.initial_velocity_max = 2.0
	cp.scale_amount_min = 0.7
	cp.scale_amount_max = 1.5
	cp.color = Color(color.r, color.g, color.b, 0.95)
	cp.color_ramp = _gradient_fade()
	cp.position = pos
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cp)


static func _fireflies(parent: Node3D, pos: Vector3, color: Color, amount: int) -> void:
	var cp := CPUParticles3D.new()
	cp.name = "Fireflies"
	cp.mesh = _particle_quad(Color(color.r, color.g, color.b, 0.85), 0.08, true)
	cp.amount = maxi(2, int(round(float(amount) * Settings.particles)))
	cp.lifetime = 9.0
	cp.preprocess = 4.0
	cp.randomness = 0.9
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(12.0, 1.2, 8.0)
	cp.direction = Vector3(0.0, 1.0, 0.0)
	cp.spread = 80.0
	cp.gravity = Vector3(0.0, 0.02, 0.0)
	cp.initial_velocity_min = 0.15
	cp.initial_velocity_max = 0.45
	cp.scale_amount_min = 0.6
	cp.scale_amount_max = 1.4
	cp.color = Color(color.r, color.g, color.b, 0.85)
	cp.color_ramp = _gradient_fade()
	cp.position = pos
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cp)


static func _mist(parent: Node3D, amount: int) -> void:
	var cp := CPUParticles3D.new()
	cp.name = "Mist"
	cp.mesh = _particle_quad(Color(0.6, 0.6, 0.82, 0.12), 0.9)
	cp.amount = maxi(2, int(round(float(amount) * Settings.particles)))
	cp.lifetime = 13.0
	cp.preprocess = 6.0
	cp.randomness = 0.8
	cp.local_coords = false
	cp.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cp.emission_box_extents = Vector3(15.0, 0.3, 9.0)
	cp.direction = Vector3(1.0, 0.05, 0.0)
	cp.spread = 18.0
	cp.gravity = Vector3(0.03, 0.01, 0.0)
	cp.initial_velocity_min = 0.06
	cp.initial_velocity_max = 0.18
	cp.scale_amount_min = 1.4
	cp.scale_amount_max = 2.8
	cp.color = Color(0.62, 0.62, 0.82, 0.14)
	cp.color_ramp = _gradient_fade()
	cp.position = Vector3(0.0, 0.6, 0.0)
	cp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(cp)


# --- МЕЛОЧИ ------------------------------------------------------------------

## Общий материал для MultiMesh-пропов: цвет задаётся tint'ом и вершинными
## цветами инстансов. kind "flat" — для травы, где текстура только мутит цвет.
static func _vertex_mat(
	color: Color,
	profile := "arena",
	kind := "stone",
	strength := 0.32,
	tex_scale_value := 0.30,
	triplanar_flag := true
) -> ShaderMaterial:
	var key := "vcol:%s:%s:%s:%.2f:%.2f:%s" % [
		profile, kind, color.to_html(), strength, tex_scale_value, str(triplanar_flag)
	]
	if _mats.has(key):
		return _mats[key]
	return _cel(key, kind, color, strength, tex_scale_value, profile, true, triplanar_flag, 3.0, 0.14)


static func _make_mesh(mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	return mi


static func clear_cache() -> void:
	_mats.clear()
	_meshes.clear()
	_tex.clear()
	_envs.clear()
