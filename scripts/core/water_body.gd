class_name WaterBody
extends Node3D
## Стилизованный водоём: один диск с toon-водой и UV-кромкой.
## Один draw call, без отражений и depth-текстуры — для GL Compatibility.

static func create(parent: Node3D, pos: Vector3, radius: float, tint := Color(0.30, 0.82, 0.78)) -> Node3D:
	if parent == null:
		return null
	var root := Node3D.new()
	root.name = "WaterBody"
	root.position = pos
	parent.add_child(root)

	var disc := CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius * 0.96
	disc.height = 0.04
	disc.radial_segments = 24
	disc.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = "Water"
	mi.mesh = disc
	var shallow := Color(tint.r * 0.40, tint.g * 0.42, tint.b * 0.44, 0.82)
	var deep := Color(tint.r * 0.07, tint.g * 0.12, tint.b * 0.16, 0.95)
	mi.material_override = Cel.water(shallow, deep, Color(0.74, 0.82, 0.78), Vector2(2.0, 2.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)

	# Каменная кромка: водоём читается как пруд, а не как зелёный диск.
	var rim := TorusMesh.new()
	rim.inner_radius = maxf(radius - 0.12, 0.2)
	rim.outer_radius = radius + 0.14
	rim.rings = 24
	rim.ring_segments = 6
	var rim_mi := MeshInstance3D.new()
	rim_mi.name = "Shore"
	rim_mi.mesh = rim
	rim_mi.position.y = -0.01
	rim_mi.material_override = Cel.material(
		"stone", Color(0.62, 0.63, 0.56), 0.9, 0.5, true, 3.0, 0.12, true, Vector2.ONE, true
	)
	rim_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim_mi)
	return root
