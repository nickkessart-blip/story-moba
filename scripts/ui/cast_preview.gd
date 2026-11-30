class_name CastPreview
extends Node3D
## Предпросмотр способности: кольцо радиуса/точки и линия направления.
## Живёт на герое, поэтому скрывается вместе с ним при смерти.

var _ring: MeshInstance3D
var _line: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _line_mat: StandardMaterial3D


func _ready() -> void:
	_ring = MeshInstance3D.new()
	_ring.mesh = Fx.torus_mesh(1.0)
	_ring_mat = Fx.ring_material(Color(1.0, 1.0, 1.0, 0.5))
	_ring.material_override = _ring_mat
	add_child(_ring)

	var bm := BoxMesh.new()
	bm.size = Vector3(0.08, 0.02, 1.0)
	_line = MeshInstance3D.new()
	_line.mesh = bm
	_line_mat = Fx.ring_material(Color(1.0, 1.0, 1.0, 0.45))
	_line.material_override = _line_mat
	add_child(_line)

	clear_shapes()


func clear_shapes() -> void:
	_ring.visible = false
	_line.visible = false
	AimCursor.set_aiming(false)


func set_circle(point: Vector3, radius: float, color: Color) -> void:
	_ring.visible = true
	_ring_mat.albedo_color = Color(color.r, color.g, color.b, 0.55)
	_ring.global_position = point + Vector3(0.0, 0.04, 0.0)
	_ring.scale = Vector3(radius, 0.03, radius)
	AimCursor.set_aiming(true)


func set_line(from: Vector3, to: Vector3, color: Color) -> void:
	var d := to - from
	d.y = 0.0
	var length := d.length()
	if length < 0.05:
		_line.visible = false
		return
	_line.visible = true
	_line_mat.albedo_color = Color(color.r, color.g, color.b, 0.5)
	_line.global_position = (from + to) * 0.5 + Vector3(0.0, 0.06, 0.0)
	_line.rotation = Vector3(0.0, atan2(d.x, d.z), 0.0)
	_line.scale = Vector3(1.0, 1.0, length)
	AimCursor.set_aiming(true)


func _exit_tree() -> void:
	AimCursor.reset()
