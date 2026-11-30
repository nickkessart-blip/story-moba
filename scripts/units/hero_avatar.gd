class_name HeroAvatar
extends Node3D
## Skinned CC0-герой (Quaternius Universal rig) вместо Node3D-манекена.
## Меш/одежда — Quaternius (CC0), анимации — Universal Animation Library (CC0),
## оружие — KayKit (CC0). Материалы переводятся на общий cel-шейдер проекта.
##
## Узел сам читает состояние родительского Unit (скорость, атака) и держит
## AnimationPlayer. Unit продолжает двигать/поворачивать AnimRoot как раньше.

const UAL1 := preload("res://assets_src/thirdparty/quaternius/anim/ual1.glb")
const ATLAS := preload("res://assets_src/textures/heroes/kenta_ranger_atlas.png")
const SKIN := preload("res://assets_src/textures/heroes/kenta_skin.png")
const SWORD_PATH := "res://assets_src/thirdparty/kaykit/weapons/sword_E.gltf"

const OUTFITS := {
	"kenta": "res://assets_src/thirdparty/quaternius/outfits/kenta_body.gltf",
}
const WEAPONS := {
	"kenta": SWORD_PATH,
}
const ATLASES := {
	"kenta": ATLAS,
}

const TARGET_HEIGHT := 1.8
const FADE := 0.16

var unit: Unit
var model: Node3D
var skeleton: Skeleton3D
var ap: AnimationPlayer
var weapon: Node3D

var _state := "idle"
var _oneshot := ""
var _oneshot_left := 0.0
var _attack_was := false
var _cast_was := false
var _sway := 0.0
var _scarf: MeshInstance3D


func build(hero_id: String) -> bool:
	var t0 := Time.get_ticks_usec()
	var outfit: String = OUTFITS.get(hero_id, "")
	if outfit == "":
		return false
	var ps: PackedScene = load(outfit)
	if ps == null:
		return false
	model = ps.instantiate()
	add_child(model)
	_fit_height()
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skeleton == null:
		push_warning("HeroAvatar: no Skeleton3D in %s" % outfit)
		return false

	var ual_root := UAL1.instantiate()
	var ual_ap := _find_ap(ual_root)
	if ual_ap == null:
		ual_root.free()
		push_warning("HeroAvatar: no AnimationPlayer in UAL1")
		return false
	ual_ap.owner = null
	ual_ap.get_parent().remove_child(ual_ap)
	model.add_child(ual_ap)
	ual_ap.root_node = NodePath("..")
	ap = ual_ap
	ual_root.free()

	_apply_materials(hero_id)
	_hide_parts(hero_id)
	_attach_weapon(hero_id)
	_build_scarf()
	_build_mask(hero_id)
	ap.play("Idle", 0.0)
	if OS.get_environment("AVATAR_DEBUG") != "":
		print("AVATAR build_ms=%.1f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	return true


func _fit_height() -> void:
	var box := _model_aabb_local(model)
	if OS.get_environment("AVATAR_DEBUG") != "":
		print("AVATAR fit aabb_local=%s" % box)
	if box.size.y > 0.01:
		scale = Vector3.ONE * (TARGET_HEIGHT / box.size.y)


func _process(delta: float) -> void:
	if unit == null:
		unit = _find_unit()
	if unit == null or ap == null:
		return
	if not unit.alive:
		if _state != "dead":
			_state = "dead"
			ap.play("Death01", 0.12)
		return
	if _state == "dead":
		_state = "idle"

	if OS.get_environment("AVATAR_DEBUG") != "" and Engine.get_process_frames() % 60 == 0:
		print("AVATAR alive=%s anim=%s t=%.2f state=%s rot=%s scale=%s pos=%s" % [
			unit.alive, ap.current_animation, ap.current_animation_position, _state,
			global_rotation_degrees, scale, global_position])

	_tick_scarf(delta)
	_tick_oneshot(delta)

	# Атака/каст: короткий one-shot поверх локомоции.
	if unit._attack_active and not _attack_was:
		_play_oneshot("Sword_Attack", 0.34)
	_attack_was = unit._attack_active

	if _oneshot_left > 0.0:
		return

	var speed := maxf(Vector2(unit.velocity.x, unit.velocity.z).length(), unit._observed_speed)
	var next := "Idle"
	if speed > unit.move_speed * 0.55:
		next = "Jog_Fwd"
	elif speed > 0.18:
		next = "Walk"
	if next != _state:
		_state = next
		ap.play(next, FADE)
	if next == "Jog_Fwd":
		ap.speed_scale = clampf(speed / maxf(unit.move_speed, 0.1), 0.9, 1.7)
	elif next == "Walk":
		ap.speed_scale = clampf(speed / 2.2, 0.8, 1.4)
	else:
		ap.speed_scale = 1.0


func _tick_oneshot(delta: float) -> void:
	if _oneshot_left <= 0.0:
		return
	_oneshot_left = maxf(_oneshot_left - delta, 0.0)
	if _oneshot_left <= 0.0 and unit.alive:
		_state = ""
		_play_locomotion_now()


func _play_oneshot(anim: String, duration: float) -> void:
	if ap == null or not ap.has_animation(anim):
		return
	var a := ap.get_animation(anim)
	var speed := a.length / maxf(duration, 0.05)
	_oneshot_left = duration
	_oneshot = anim
	ap.speed_scale = clampf(speed, 0.6, 2.6)
	ap.play(anim, 0.06)


func _play_locomotion_now() -> void:
	if unit == null or ap == null:
		return
	var speed := maxf(Vector2(unit.velocity.x, unit.velocity.z).length(), unit._observed_speed)
	var next := "Idle"
	if speed > unit.move_speed * 0.55:
		next = "Jog_Fwd"
	elif speed > 0.18:
		next = "Walk"
	_state = next
	ap.speed_scale = 1.0
	ap.play(next, FADE)


func _apply_materials(hero_id: String) -> void:
	var atlas: Texture2D = ATLASES.get(hero_id, null)
	var stack: Array[Node] = [model]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.set_meta("keep_mat", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var mesh := mi.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var src := mesh.surface_get_material(s)
				var albedo: Texture2D = null
				var mat_name := ""
				if src is BaseMaterial3D:
					var bm := src as BaseMaterial3D
					albedo = bm.albedo_texture
					mat_name = bm.resource_name
				if mat_name.contains("Ranger") and atlas != null:
					albedo = atlas
				elif mat_name.contains("Regular") and SKIN != null:
					albedo = SKIN
				var m := Cel.material("paint", Color(0.86, 0.88, 0.92), 1.0, 1.0, true, 3.0, 0.18, false)
				m.resource_name = mat_name
				m.set_shader_parameter("use_texture", albedo != null)
				if albedo != null:
					m.set_shader_parameter("albedo_tex", albedo)
				m.set_shader_parameter("texture_strength", 0.92)
				m.set_shader_parameter("rim_color", Color(0.55, 0.62, 0.95))
				m.set_shader_parameter("rim_strength", 0.34)
				var outlined := Cel.outlined(m, Color(0.015, 0.022, 0.040), 0.013)
				outlined.resource_name = mat_name
				mi.set_surface_override_material(s, outlined)
		for c in n.get_children():
			stack.append(c)


func _hide_parts(hero_id: String) -> void:
	if hero_id == "kenta":
		# Лёгкий синоби без рыцарского наплечника.
		for n in model.find_children("*Pauldron*", "MeshInstance3D", true, false):
			(n as Node3D).visible = false


func _attach_weapon(hero_id: String) -> void:
	var path: String = WEAPONS.get(hero_id, "")
	if path == "" or skeleton == null:
		return
	var ps: PackedScene = load(path)
	if ps == null:
		push_warning("HeroAvatar: missing weapon %s" % path)
		return
	var attach := BoneAttachment3D.new()
	attach.name = "WeaponHand"
	attach.bone_name = "hand_r"
	skeleton.add_child(attach)
	weapon = ps.instantiate() as Node3D
	attach.add_child(weapon)
	# KayKit-клинок: 1.79 м по +Y, рукоять ниже нуля; 0.55 → ~1 м.
	weapon.scale = Vector3.ONE * 0.40
	weapon.rotation_degrees = Vector3(90, 0, 0)
	_apply_weapon_materials(weapon)


func _apply_weapon_materials(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			mi.set_meta("keep_mat", true)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			var mesh := mi.mesh
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var src := mesh.surface_get_material(s)
				var albedo: Texture2D = null
				if src is BaseMaterial3D:
					albedo = (src as BaseMaterial3D).albedo_texture
				var m := Cel.material("paint", Color(0.94, 0.96, 1.0), 1.0, 1.0, false, 3.0, 0.35, false)
				m.set_shader_parameter("use_texture", albedo != null)
				if albedo != null:
					m.set_shader_parameter("albedo_tex", albedo)
				m.set_shader_parameter("texture_strength", 0.85)
				mi.set_surface_override_material(s, Cel.outlined(m, Color(0.02, 0.025, 0.04), 0.008))
		for c in n.get_children():
			stack.append(c)


func _build_scarf() -> void:
	_scarf = MeshInstance3D.new()
	_scarf.name = "Scarf"
	_scarf.mesh = _scarf_mesh(0.15, 0.55, _state)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_scarf.material_override = mat
	_scarf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_scarf.set_meta("keep_mat", true)
	add_child(_scarf)
	# Крепление у шеи в пространстве модели, ткань уходит назад (−Z) и вниз.
	_scarf.position = Vector3(0.0, 1.50, -0.24)
	_scarf.rotation_degrees = Vector3(-12.0, 0.0, 0.0)


func _build_mask(hero_id: String) -> void:
	if hero_id != "kenta" or skeleton == null:
		return
	var idx := skeleton.find_bone("Head")
	if idx < 0:
		idx = skeleton.find_bone("head")
	if idx < 0:
		return
	var attach := BoneAttachment3D.new()
	attach.name = "MaskBone"
	attach.bone_name = skeleton.get_bone_name(idx)
	skeleton.add_child(attach)
	var rest := skeleton.get_bone_global_rest(idx)
	attach.transform = rest.affine_inverse() * Transform3D(Basis(), Vector3(0.0, 1.64, 0.085))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.84, 0.36)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 2:
		var q := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.044, 0.012)
		q.mesh = quad
		q.material_override = mat
		q.position = Vector3(-0.046 if i == 0 else 0.046, 0.0, 0.002)
		q.rotation_degrees.z = -9.0 if i == 0 else 9.0
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.set_meta("keep_mat", true)
		attach.add_child(q)


func _tick_scarf(delta: float) -> void:
	if _scarf == null:
		return
	_sway += delta
	var wind := sin(_sway * 2.3) * 0.10 + sin(_sway * 3.7) * 0.04
	_scarf.rotation_degrees = Vector3(-12.0 + wind * 14.0, wind * 10.0, wind * 6.0)


func _scarf_mesh(width: float, length: float, wave: String) -> ArrayMesh:
	var segs := 6
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for i in segs + 1:
		var t := float(i) / float(segs)
		var w := width * (1.0 - 0.85 * t) + 0.015
		var x := sin(t * 3.0 + _sway) * 0.05 * t + 0.04 * t
		var y := -t * length
		var z := -t * length * 0.18 + sin(t * 4.0) * 0.03
		verts.append(Vector3(x - w * 0.5, y, z))
		verts.append(Vector3(x + w * 0.5, y, z))
		normals.append(Vector3.FORWARD)
		normals.append(Vector3.FORWARD)
		var c := Color(0.30, 0.18, 0.50).lerp(Color(0.55, 0.36, 0.85), t)
		colors.append(c)
		colors.append(c)
	for i in segs:
		var a := i * 2
		indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null


func _find_unit() -> Unit:
	var n: Node = get_parent()
	while n != null:
		if n is Unit:
			return n as Unit
		n = n.get_parent()
	return null


func _model_aabb_local(root: Node) -> AABB:
	var box := AABB()
	var first := true
	var inv: Transform3D = (root as Node3D).global_transform.affine_inverse()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = (inv * mi.global_transform) * mi.get_aabb()
				box = b if first else box.merge(b)
				first = false
		for c in n.get_children():
			stack.append(c)
	return box


func _model_aabb(root: Node) -> AABB:
	var box := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = mi.global_transform * mi.get_aabb()
				box = b if first else box.merge(b)
				first = false
		for c in n.get_children():
			stack.append(c)
	return box
