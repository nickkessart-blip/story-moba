class_name Fx
extends RefCounted
## Эффекты и общие меши-кольца. Всё кэшируется: создание TorusMesh/Material
## в бою даёт фриз на компиляции шейдера, поэтому первый экземпляр
## прогревается на старте (main._warmup).

static var _torus_cache: Dictionary = {}


static func torus_mesh(radius: float) -> TorusMesh:
	var key := "%.2f" % radius
	if _torus_cache.has(key):
		return _torus_cache[key]
	var m := TorusMesh.new()
	m.outer_radius = radius
	m.inner_radius = maxf(radius - maxf(radius * 0.045, 0.03), radius * 0.8)
	m.rings = 48
	m.ring_segments = 4
	_torus_cache[key] = m
	return m


static func ring_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	return mat


## Постоянное кольцо: единичный тор, растянутый до нужного радиуса.
static func ring_node(radius: float, color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = torus_mesh(1.0)
	mi.material_override = ring_material(color)
	mi.scale = Vector3(radius, 0.03, radius)
	return mi


## Разовое расширяющееся кольцо с затуханием.
static func ring(parent: Node, point: Vector3, radius: float, color: Color, duration := 0.35) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var mi := ring_node(radius, Color(color.r, color.g, color.b, 0.55))
	parent.add_child(mi)
	if parent is Node3D:
		mi.global_position = point + Vector3(0.0, 0.03, 0.0)
	var tw := parent.create_tween()
	tw.tween_property(mi, "scale", Vector3(radius * 1.18, 0.03, radius * 1.18), duration)
	tw.parallel().tween_property(mi.material_override, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)


## Короткая вспышка попадания.
static func flash(parent: Node, point: Vector3, color: Color) -> void:
	ring(parent, point, 0.55, color, 0.16)


static func clear_cache() -> void:
	_torus_cache.clear()
