class_name Fx
extends RefCounted
## Дешёвые эффекты без частиц: кольцо на земле, затухающее по альфе.
## В Compatibility alpha-блендинг дорогой, поэтому эффект живёт доли секунды
## и не перекрывает пол-экрана.

static func ring(parent: Node, point: Vector3, radius: float, color: Color, duration := 0.35) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = 0.06
	mi.mesh = mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, 0.5)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = mat

	parent.add_child(mi)
	if parent is Node3D:
		mi.global_position = point + Vector3(0.0, 0.05, 0.0)

	var tw := parent.create_tween()
	tw.tween_property(mi, "scale", Vector3(1.15, 1.0, 1.15), duration)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, duration)
	tw.tween_callback(mi.queue_free)
