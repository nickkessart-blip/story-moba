class_name Cel
extends RefCounted
## Общий toon-материал проекта: handpainted текстура + 2–3 полосы света + rim.
## unshaded, поэтому работает в GL Compatibility без теней и PBR.

const SHADER := preload("res://assets/shaders/cel.gdshader")
const STONE_TEX := preload("res://assets/textures/cel_stone.png")
const PAINT_TEX := preload("res://assets/textures/cel_paint.png")

static var _cache: Dictionary = {}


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
	uv_tiles := Vector2.ONE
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
		_:
			use_texture = false
			if strength < 0.0:
				strength = 0.0
			if scale < 0.0:
				scale = 0.2
	var key := "%s|%s|%.3f|%.3f|%s|%.2f|%.2f|%s|%s" % [
		kind, tint.to_html(), strength, scale, str(vertex_color), bands, rim,
		str(triplanar), str(uv_tiles)
	]
	if _cache.has(key):
		return _cache[key]

	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("use_texture", use_texture)
	m.set_shader_parameter("albedo_tex", STONE_TEX if kind == "stone" else PAINT_TEX)
	m.set_shader_parameter("texture_strength", strength)
	m.set_shader_parameter("triplanar", triplanar)
	m.set_shader_parameter("tex_scale", scale)
	m.set_shader_parameter("use_vertex_color", vertex_color)
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("bands", bands)
	m.set_shader_parameter("rim_strength", rim)
	m.set_shader_parameter("uv_tiles", uv_tiles)
	_cache[key] = m
	return m


static func clear_cache() -> void:
	_cache.clear()
