class_name MatLib
extends RefCounted
## Общие материалы. Кэш обязателен: создание StandardMaterial3D на каждый юнит
## съедает видеопамять и ломает батчинг на слабых GPU.

static var _cache: Dictionary = {}


static func solid(color: Color) -> StandardMaterial3D:
	var key := "solid:%s" % color.to_html()
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.95
	m.metallic = 0.0
	_cache[key] = m
	return m


## Материал для билбордов (полоски HP), всегда лицом к камере.
static func billboard(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	return m


static func clear_cache() -> void:
	_cache.clear()
