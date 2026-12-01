class_name Cel
extends RefCounted
## Общий toon-материал проекта: handpainted текстура + 2–3 полосы света + rim.
## unshaded, поэтому работает в GL Compatibility без теней и PBR.

const SHADER := preload("res://assets/shaders/cel.gdshader")
const BB_SHADER := preload("res://assets/shaders/cel_bb.gdshader")
const LIT_SHADER := preload("res://assets/shaders/cel_lit.gdshader")
const LIT_BB_SHADER := preload("res://assets/shaders/cel_lit_bb.gdshader")
const WATER_SHADER := preload("res://assets/shaders/water.gdshader")
const FOLIAGE_SHADER := preload("res://assets/shaders/foliage.gdshader")
const MAGIC_SHADER := preload("res://assets/shaders/magic.gdshader")
const OUTLINE_SHADER := preload("res://assets/shaders/outline.gdshader")
const STONE_TEX := preload("res://assets/textures/cel_stone.png")
const PAINT_TEX := preload("res://assets/textures/cel_paint.png")
const ENV_TEX_PATHS := {
	"wood": "res://assets/textures/cel_wood.png",
	"bark": "res://assets/textures/cel_bark.png",
	"cloth": "res://assets/textures/cel_cloth.png",
	"metal": "res://assets/textures/cel_metal.png",
	"leather": "res://assets/textures/cel_leather.png",
	"rune": "res://assets/textures/cel_rune.png",
}
const SKIN_TEX_PATHS := {
	"gold": "res://assets/textures/skins/skin_gold.png",
	"obsidian": "res://assets/textures/skins/skin_obsidian.png",
	"ivory": "res://assets/textures/skins/skin_ivory.png",
	"ember": "res://assets/textures/skins/skin_ember.png",
	"jade": "res://assets/textures/skins/skin_jade.png",
	"frost": "res://assets/textures/skins/skin_frost.png",
}

static var _cache: Dictionary = {}
static var _skin_tex_cache: Dictionary = {}
static var _water_cache: Dictionary = {}
static var _foliage_cache: Dictionary = {}
static var _magic_cache: Dictionary = {}
static var _outline_cache: Dictionary = {}


## kind: "stone" | "paint" | "flat"
static func material(
	kind: String,
	tint: Color,
	texture_strength := -1.0,
	tex_scale := -1.0,
	vertex_color := true,
	bands := 3.0,
	rim := 0.18,
	triplanar := true,
	uv_tiles := Vector2.ONE,
	triplanar_object := true,
	double_sided := false,
	lit := false
) -> ShaderMaterial:
	var strength := texture_strength
	var scale := tex_scale
	var use_texture := true
	match kind:
		"stone":
			if strength < 0.0:
				strength = 0.9
			if scale < 0.0:
				scale = 0.18
		"paint":
			if strength < 0.0:
				strength = 0.30
			if scale < 0.0:
				scale = 0.55
		"flat":
			use_texture = false
			if strength < 0.0:
				strength = 0.0
			if scale < 0.0:
				scale = 0.2
		_:
			# skin kinds: gold / obsidian / ivory / ember / jade / frost
			if strength < 0.0:
				strength = 0.85
			if scale < 0.0:
				scale = 0.5
	# Тёмные скин-материалы (obsidian/ember) иначе уходят в чёрный: поднимаем тинт.
	var lift := 1.0
	match kind:
		"obsidian":
			lift = 2.55
		"ember":
			lift = 1.75
		"jade":
			lift = 1.30
	if lift != 1.0:
		tint = Color(
			minf(tint.r * lift, 1.0),
			minf(tint.g * lift, 1.0),
			minf(tint.b * lift, 1.0),
			tint.a
		)
	var key := "%s|%s|%.3f|%.3f|%s|%.2f|%.2f|%s|%s|%s|%s|%s" % [
		kind, tint.to_html(), strength, scale, str(vertex_color), bands, rim,
		str(triplanar), str(uv_tiles), str(triplanar_object), str(double_sided), str(lit)
	]
	if _cache.has(key):
		return _cache[key]

	var m := ShaderMaterial.new()
	if lit:
		m.shader = LIT_BB_SHADER if double_sided else LIT_SHADER
	else:
		m.shader = BB_SHADER if double_sided else SHADER
	m.set_shader_parameter("use_texture", use_texture)
	m.set_shader_parameter("albedo_tex", _texture_for(kind))
	m.set_shader_parameter("texture_strength", strength)
	m.set_shader_parameter("triplanar", triplanar)
	m.set_shader_parameter("triplanar_object", triplanar_object)
	m.set_shader_parameter("tex_scale", scale)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("bands", bands)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("uv_tiles", uv_tiles)
	_cache[key] = m
	return m


static func _texture_for(kind: String) -> Texture2D:
	if kind == "stone":
		return STONE_TEX
	if kind == "paint" or kind == "flat":
		return PAINT_TEX
	if _skin_tex_cache.has(kind):
		return _skin_tex_cache[kind]
	var path: String = SKIN_TEX_PATHS.get(kind, "")
	if path == "":
		path = ENV_TEX_PATHS.get(kind, "")
	if path != "" and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex != null:
			_skin_tex_cache[kind] = tex
			return tex
	return PAINT_TEX


## Материал с внешней текстурой (Blockbench/glTF-атлас), той же toon-формулой.
## emissive > 0 — текстура светится сама (угли, кристалл, руны).
## double_sided — для незамкнутых мешей Blockbench, чтобы не было дырок.
static func textured(tex: Texture2D, tint := Color.WHITE, strength := 1.0, vertex_color := false, emissive := 0.0, double_sided := true, alpha_cut := 0.0, lit := false) -> ShaderMaterial:
	var key := "tex:%d|%s|%.2f|%s|%.2f|%s|%.2f|%s" % [tex.get_instance_id(), tint.to_html(), strength, str(vertex_color), emissive, str(double_sided), alpha_cut, str(lit)]
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	if lit:
		m.shader = LIT_BB_SHADER if (double_sided or alpha_cut > 0.0) else LIT_SHADER
	else:
		m.shader = BB_SHADER if (double_sided or alpha_cut > 0.0) else SHADER
	m.set_shader_parameter("use_texture", true)
	m.set_shader_parameter("albedo_tex", tex)
	m.set_shader_parameter("texture_strength", strength)
	m.set_shader_parameter("triplanar", false)
	m.set_shader_parameter("triplanar_object", false)
	m.set_shader_parameter("uv_tiles", Vector2.ONE)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("bands", 3.0)
	m.set_shader_parameter("rim_strength", 0.0 if emissive > 0.5 else 0.12)
	m.set_shader_parameter("emissive", emissive)
	m.set_shader_parameter("use_alpha_cut", alpha_cut > 0.0)
	m.set_shader_parameter("alpha_cut", alpha_cut if alpha_cut > 0.0 else 0.35)
	_cache[key] = m
	return m


## Стилизованная вода для прудов/рек. Один материал на водоём.
static func water(
	shallow: Color = Color(0.14, 0.38, 0.38, 0.80),
	deep: Color = Color(0.03, 0.09, 0.14, 0.94),
	foam: Color = Color(0.80, 0.88, 0.84),
	uv_tiles := Vector2(3.0, 3.0)
) -> ShaderMaterial:
	var key := "%s|%s|%s|%s" % [shallow.to_html(), deep.to_html(), foam.to_html(), str(uv_tiles)]
	if _water_cache.has(key):
		return _water_cache[key]
	var m := ShaderMaterial.new()
	m.shader = WATER_SHADER
	m.set_shader_parameter("shallow_color", shallow)
	m.set_shader_parameter("deep_color", deep)
	m.set_shader_parameter("foam_color", foam)
	m.set_shader_parameter("albedo_tex", STONE_TEX)
	m.set_shader_parameter("uv_tiles", uv_tiles)
	_water_cache[key] = m
	return m


## Трава/листва с ветром. top/bottom — градиент, sway — амплитуда.
static func foliage(
	top: Color = Color(0.46, 0.62, 0.32),
	bottom: Color = Color(0.16, 0.24, 0.15),
	sway := 0.16,
	use_texture := false,
	alpha_cut := 0.0
) -> ShaderMaterial:
	var key := "%s|%s|%.2f|%s|%.2f" % [top.to_html(), bottom.to_html(), sway, str(use_texture), alpha_cut]
	if _foliage_cache.has(key):
		return _foliage_cache[key]
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("bottom_color", bottom)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("use_texture", use_texture)
	m.set_shader_parameter("alpha_cut", alpha_cut)
	m.set_shader_parameter("albedo_tex", PAINT_TEX)
	_foliage_cache[key] = m
	return m


## Аддитивная магия/руны/кристаллы. ring > 0 — кольцо вместо заливки.
static func magic(color_a: Color = Color(0.30, 0.90, 0.90), color_b: Color = Color(0.95, 0.98, 1.0), ring := 0.0) -> ShaderMaterial:
	var key := "%s|%s|%.2f" % [color_a.to_html(), color_b.to_html(), ring]
	if _magic_cache.has(key):
		return _magic_cache[key]
	var m := ShaderMaterial.new()
	m.shader = MAGIC_SHADER
	m.set_shader_parameter("color_a", color_a)
	m.set_shader_parameter("color_b", color_b)
	m.set_shader_parameter("ring", ring)
	_magic_cache[key] = m
	return m


## Обвести материал тёмным контуром (inverted hull). Возвращает копию материала,
## чтобы не включать контур у общих материалов крипов/пропов.
static func outlined(mat: ShaderMaterial, color := Color(0.025, 0.035, 0.055), width := 0.028) -> ShaderMaterial:
	var key := "%s|%s|%.3f" % [str(mat.get_instance_id()), color.to_html(), width]
	if _outline_cache.has(key):
		return _outline_cache[key]
	var m := mat.duplicate() as ShaderMaterial
	var o := ShaderMaterial.new()
	o.shader = OUTLINE_SHADER
	o.set_shader_parameter("outline_color", color)
	o.set_shader_parameter("outline_width", width)
	m.next_pass = o
	_outline_cache[key] = m
	return m


static func clear_cache() -> void:
	_cache.clear()
	_water_cache.clear()
	_foliage_cache.clear()
	_magic_cache.clear()
	_outline_cache.clear()
