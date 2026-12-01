class_name CaveBuilder
extends RefCounted
## «Затопленная пещера»: модульные залы/коридоры Kenney Cave Kit.
## Вся статика слита в 3 ArrayMesh: пещерный атлас, каменные пропы, кристаллы.
## Ветка вызывается только для mission_id == "sunken_cave"; катакомбы и арены не трогаем.

const DIR := "res://assets_src/thirdparty/cave/kit/"
const GRAVE := "res://assets_src/thirdparty/cave/graveyard/"
const ROOM_L := DIR + "room-large.glb"
const ROOM_S := DIR + "room-small.glb"
const CORRIDOR := DIR + "corridor-wide.glb"
const GATE_ROCK := DIR + "gate-rock.glb"
const GATE := DIR + "gate.glb"
const GATE_BARS := DIR + "gate-metal-bars.glb"
const ROCK := GRAVE + "rocks.glb"
const ROCK_TALL := GRAVE + "rocks-tall.glb"

const FOG := Color(0.020, 0.060, 0.072)
const FLOOR_Y := 0.02

static var _cave_mat: ShaderMaterial = null
static var _rock_mat: ShaderMaterial = null


static func build(parent: Node3D) -> Node3D:
	if parent == null or parent.has_node("Cave"):
		return null
	var root := Node3D.new()
	root.name = "Cave"
	parent.add_child(root)

	# Старые серые укрытия арены внутри пещеры не нужны.
	for i in range(1, 5):
		var cover := parent.get_node_or_null("Arena/Cover%d" % i)
		if cover != null:
			cover.queue_free()

	# 3 зала/коридора по оси X: старт → арена → логово патриарха.
	var shell_parts: Array = []
	_add(shell_parts, ROOM_L, Vector3(-10.0, FLOOR_Y, 0.0))
	_add(shell_parts, CORRIDOR, Vector3(4.0, FLOOR_Y, 0.0))
	_add(shell_parts, ROOM_S, Vector3(14.0, FLOOR_Y, 0.0))
	# Каменная арка на переходе из стартового зала в центральный.
	_add(shell_parts, GATE_ROCK, Vector3(0.0, FLOOR_Y, 0.0), PI * 0.5)
	_add(shell_parts, GATE, Vector3(-10.0, FLOOR_Y, 9.75))
	_add(shell_parts, GATE, Vector3(4.0, FLOOR_Y, -3.62))
	_add(shell_parts, GATE_BARS, Vector3(14.0, FLOOR_Y, -5.72))
	_mesh_node(root, "CaveShell", _merge(shell_parts), _material())

	var rock_parts: Array = []
	_add(rock_parts, ROCK_TALL, Vector3(-16.0, FLOOR_Y + 0.9, -6.8), 0.7, 1.55)
	_add(rock_parts, ROCK, Vector3(12.6, FLOOR_Y + 0.8, 3.8), -1.1, 1.35)
	_mesh_node(root, "CaveRocks", _merge(rock_parts), _rock_material())

	_floor_fill(root)
	_crystals(root)
	_pools(root)
	_lights(root)
	_chest(root)
	_npc(root)
	return root


static func _add(parts: Array, path: String, pos: Vector3, yaw := 0.0, scale := 1.0) -> void:
	var basis := Basis(Vector3.UP, yaw).scaled(Vector3.ONE * scale)
	parts.append([path, Transform3D(basis, pos)])


static func _merge(parts: Array) -> ArrayMesh:
	if parts.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for item in parts:
		var path := String(item[0])
		var xf: Transform3D = item[1]
		var ps := load(path) as PackedScene
		if ps == null:
			continue
		var inst := ps.instantiate()
		if inst is Node3D:
			any = _append(st, inst, xf) or any
		inst.free()
	if not any:
		return null
	return st.commit() as ArrayMesh


static func _append(st: SurfaceTool, node: Node, xf: Transform3D) -> bool:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	var any := false
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s in mi.mesh.get_surface_count():
				st.append_from(mi.mesh, s, t)
				any = true
	for c in node.get_children():
		any = _append(st, c, t) or any
	return any


static func _mesh_node(root: Node3D, node_name: String, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _material() -> ShaderMaterial:
	if _cave_mat != null:
		return _cave_mat
	var tex := load(DIR + "Textures/colormap.png") as Texture2D
	_cave_mat = Cel.textured(tex, Color(0.34, 0.72, 0.98), 1.0, false, 0.0, true)
	_cave_mat.set_shader_parameter("fog_density", 0.040 if Settings.fog else 0.0)
	_cave_mat.set_shader_parameter("fog_color", FOG)
	return _cave_mat


static func _rock_material() -> ShaderMaterial:
	if _rock_mat != null:
		return _rock_mat
	var tex := load(GRAVE + "Textures/colormap.png") as Texture2D
	_rock_mat = Cel.textured(tex, Color(0.30, 0.56, 0.78), 1.0, false, 0.0, true)
	_rock_mat.set_shader_parameter("fog_density", 0.040 if Settings.fog else 0.0)
	_rock_mat.set_shader_parameter("fog_color", FOG)
	return _rock_mat


## Тёмная заливка пола под модулями: закрывает старую арену в проёмах между залами.
static func _floor_fill(root: Node3D) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(39.6, 23.6)
	var mi := MeshInstance3D.new()
	mi.name = "CaveFloorFill"
	mi.mesh = plane
	mi.position = Vector3(0.0, 0.006, 0.0)
	var base := Cel.textured(load(DIR + "Textures/colormap.png") as Texture2D, Color(0.26, 0.62, 0.92), 1.0, false, 0.0, true)
	var mat := base.duplicate() as ShaderMaterial
	mat.set_shader_parameter("uv_tiles", Vector2(10.0, 6.0))
	mat.set_shader_parameter("fog_density", 0.040 if Settings.fog else 0.0)
	mat.set_shader_parameter("fog_color", FOG)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## Кристаллы: один ArrayMesh на все кластеры + точечные источники света.
static func _crystals(root: Node3D) -> void:
	var clusters := [
		Vector3(-16.6, 0.0, -7.4), Vector3(-17.0, 0.0, 7.0),
		Vector3(-14.4, 0.0, 2.6), Vector3(7.0, 0.0, 6.1),
		Vector3(17.0, 0.0, 2.8),
	]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var crystal := CylinderMesh.new()
	crystal.top_radius = 0.02
	crystal.bottom_radius = 0.22
	crystal.height = 1.3
	crystal.radial_segments = 5
	crystal.rings = 1
	var any := false
	for c in clusters.size():
		var center: Vector3 = clusters[c]
		for i in 5:
			var angle := TAU * float(i) / 5.0 + float(c) * 0.7
			var radius := 0.18 + 0.12 * float(i % 2)
			var s := 0.55 + 0.25 * float((i + c) % 3)
			var b := Basis(Vector3.UP, angle)
			b = b * Basis(Vector3.RIGHT, 0.26 * sin(angle * 1.7))
			b = b * Basis(Vector3.BACK, 0.24 * cos(angle * 1.3))
			b = b.scaled(Vector3(0.85, s, 0.85))
			var pos := center + Vector3(cos(angle) * radius, 0.62 * s, sin(angle) * radius)
			st.append_from(crystal, 0, Transform3D(b, pos))
			any = true
	if not any:
		return
	var mesh := st.commit() as ArrayMesh
	var mi := MeshInstance3D.new()
	mi.name = "CaveCrystals"
	mi.mesh = mesh
	mi.material_override = EnvKit.emissive(Color(0.20, 0.95, 0.76), 2.3, 0.94)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _pools(root: Node3D) -> void:
	_pool(root, Vector3(-6.2, 0.045, 4.4), 1.65)
	_pool(root, Vector3(6.8, 0.045, 2.2), 1.25)
	_pool(root, Vector3(13.6, 0.045, -2.0), 1.05)


## Затопленные пятна: тонкий матовый диск, без отражений и чёрных дыр.
static func _pool(root: Node3D, pos: Vector3, radius: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.92
	mesh.height = 0.012
	mesh.radial_segments = 28
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = "CavePool"
	mi.mesh = mesh
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.06, 0.24, 0.28, 0.42)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _lights(root: Node3D) -> void:
	_flicker(root, "CrystalLightA", Vector3(-16.6, 1.7, -7.4), Color(0.24, 0.95, 0.78), 1.15, 8.5)
	_flicker(root, "CrystalLightB", Vector3(-17.0, 1.7, 7.0), Color(0.26, 0.92, 0.80), 1.0, 8.0)
	_flicker(root, "CrystalLightC", Vector3(7.0, 1.7, 6.1), Color(0.22, 0.90, 0.76), 1.0, 8.0)
	_flicker(root, "CrystalLightStart", Vector3(-14.4, 1.6, 2.6), Color(0.22, 0.86, 0.86), 1.25, 9.0)
	_static_light(root, "CrystalLightD", Vector3(17.0, 1.7, 2.8), Color(0.24, 0.92, 0.78), 1.1, 8.0)
	_static_light(root, "StartFill", Vector3(-13.5, 2.4, -2.0), Color(0.28, 0.74, 0.86), 0.9, 10.0)
	_static_light(root, "PatriarchLight", Vector3(10.5, 2.4, 0.0), Color(0.30, 0.80, 0.92), 1.35, 10.0)


static func _flicker(root: Node3D, node_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var flicker := PropFlicker.new()
	flicker.name = node_name
	root.add_child(flicker)
	flicker.position = pos
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	flicker.add_child(light)
	flicker.light = light
	flicker.base_energy = energy


static func _static_light(root: Node3D, node_name: String, pos: Vector3, color: Color, energy: float, light_range: float) -> void:
	var light := OmniLight3D.new()
	light.name = node_name
	light.position = pos
	light.light_color = color
	light.light_energy = energy
	light.omni_range = light_range
	light.omni_attenuation = 1.2
	light.shadow_enabled = false
	root.add_child(light)


static func _chest(root: Node3D) -> void:
	var chest := LootChest.new()
	chest.name = "CaveLootChest"
	root.add_child(chest)
	chest.position = Vector3(15.3, 0.09, 1.7)
	chest.rotation.y = PI * 0.82


static func _npc(root: Node3D) -> void:
	var npc := DungeonNpc.new()
	npc.name = "DrownedSpirit"
	npc.variant = "cave"
	npc.model_path = GRAVE + "character-ghost.glb"
	npc.spirit_name = "Затопленный дух"
	npc.tint = Color(0.56, 0.88, 1.0)
	root.add_child(npc)
	npc.position = Vector3(-14.6, FLOOR_Y, -2.8)
