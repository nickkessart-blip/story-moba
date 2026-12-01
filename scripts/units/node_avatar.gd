class_name NodeAvatar
extends Node3D
## Низкополигональный CC0-персонаж Kenney Graveyard (node-анимации, без скелета).
## Сам читает состояние родительского Unit: движение, атаку и смерть.
## Материалы — cel-шейдер проекта; цвет тела юнита НЕ перекрашивает модель.

const FADE := 0.18
const ATTACK_FALLBACK := 0.36

const ANIM_IDLE := ["idle", "static"]
const ANIM_WALK := ["walk"]
const ANIM_SPRINT := ["sprint", "run"]
const ANIM_ATTACK := ["attack-melee-right", "attack-melee-left", "attack", "melee"]
const ANIM_DIE := ["die", "death"]

var model_path := ""
var target_height := 1.75
var yaw_offset := 0.0
var tint := Color(1.0, 1.0, 1.0)
var autoplay := "idle"
var hover := 0.0

var unit: Unit = null
var model: Node3D = null
var ap: AnimationPlayer = null

var _state := ""
var _oneshot_left := 0.0
var _attack_was := false
var _built := false


func _ready() -> void:
	_build()
	if unit == null:
		unit = _find_unit()


## Cel-материал на все меши готового glTF-пропа. Используется и сундуком.
static func dress_meshes(root: Node, color := Color(1.0, 1.0, 1.0)) -> void:
	if root == null:
		return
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
				var tex: Texture2D = null
				if src is BaseMaterial3D:
					tex = (src as BaseMaterial3D).albedo_texture
				var mat: ShaderMaterial
				if tex != null:
					mat = Cel.textured(tex, color, 1.0, false, 0.0, true)
				else:
					var albedo := Color.WHITE
					if src is BaseMaterial3D:
						albedo = (src as BaseMaterial3D).albedo_color
					mat = Cel.material("flat", Color(albedo.r * color.r, albedo.g * color.g, albedo.b * color.b), 0.0, 0.3, false, 3.0, 0.2, false)
				mat.set_shader_parameter("fog_density", 0.035 if Settings.fog else 0.0)
				mat.set_shader_parameter("fog_color", Color(0.045, 0.065, 0.075))
				mi.set_surface_override_material(s, mat)
		for c in n.get_children():
			stack.append(c)


func _build() -> void:
	if _built or model_path == "":
		return
	var ps := load(model_path) as PackedScene
	if ps == null:
		push_warning("NodeAvatar: missing " + model_path)
		return
	model = ps.instantiate() as Node3D
	if model == null:
		return
	_built = true
	model.name = "Model"
	model.rotation.y = yaw_offset
	add_child(model)

	var box := _aabb(model, Transform3D.IDENTITY)
	var scale_k := target_height / maxf(box.size.y, 0.001)
	model.scale = Vector3.ONE * scale_k
	model.position = Vector3(0.0, hover - box.position.y * scale_k, 0.0)
	dress_meshes(model, tint)

	ap = _find_ap(model)
	if ap == null:
		push_warning("NodeAvatar: no AnimationPlayer in " + model_path)
		return
	for name in ANIM_IDLE + ANIM_WALK + ANIM_SPRINT:
		_set_loop(name)
	_play(autoplay, 0.0)
	_state = autoplay


func _set_loop(name: String) -> void:
	var anim := _find_anim(name)
	if anim == "":
		return
	var a := ap.get_animation(anim)
	if a != null:
		a.loop_mode = Animation.LOOP_LINEAR


func _play(wanted: String, blend := FADE) -> void:
	if ap == null:
		return
	var name := _find_anim(wanted)
	if name == "":
		return
	ap.play(name, blend)


func _find_anim(wanted: String) -> String:
	if ap == null:
		return ""
	for a in ap.get_animation_list():
		if String(a).to_lower() == wanted.to_lower():
			return String(a)
	for a in ap.get_animation_list():
		if String(a).to_lower().contains(wanted.to_lower()):
			return String(a)
	return ""


func _oneshot(wanted: String, duration: float) -> void:
	if ap == null:
		return
	var name := _find_anim(wanted)
	if name == "":
		return
	var a := ap.get_animation(name)
	var speed := 1.0
	if a != null and a.length > 0.01:
		speed = a.length / maxf(duration, 0.05)
	ap.speed_scale = clampf(speed, 0.65, 2.4)
	_oneshot_left = duration
	ap.play(name, 0.06)


func _process(delta: float) -> void:
	if not _built or ap == null:
		return
	if unit == null:
		unit = _find_unit()
	if unit == null:
		if _state != autoplay:
			_state = autoplay
			ap.speed_scale = 1.0
			_play(autoplay)
		return

	if not unit.alive:
		if _state != "dead":
			_state = "dead"
			ap.speed_scale = 1.0
			_play("die", 0.12)
		return
	if _state == "dead":
		_state = ""
		ap.speed_scale = 1.0

	if unit._attack_active and not _attack_was:
		var duration := clampf(unit.attack_interval * 0.42, 0.22, 0.5)
		if duration <= 0.0:
			duration = ATTACK_FALLBACK
		_oneshot("attack-melee-right", duration)
	_attack_was = unit._attack_active

	if _oneshot_left > 0.0:
		_oneshot_left = maxf(_oneshot_left - delta, 0.0)
		if _oneshot_left <= 0.0:
			_state = ""
			ap.speed_scale = 1.0
			_play_locomotion()
		return

	_play_locomotion()


func _play_locomotion() -> void:
	if unit == null or ap == null:
		return
	var speed := maxf(Vector2(unit.velocity.x, unit.velocity.z).length(), unit._observed_speed)
	var next := "idle"
	if speed > maxf(unit.move_speed * 0.62, 0.9):
		next = "sprint"
	elif speed > 0.16:
		next = "walk"
	if next != _state:
		_state = next
		_play(next)
	if next == "sprint":
		ap.speed_scale = clampf(speed / maxf(unit.move_speed, 0.1), 0.8, 1.55)
	elif next == "walk":
		ap.speed_scale = clampf(speed / 2.2, 0.75, 1.35)
	else:
		ap.speed_scale = 1.0


func _aabb(node: Node, xf: Transform3D) -> AABB:
	var t := xf
	if node is Node3D:
		t = xf * (node as Node3D).transform
	var out := AABB()
	var has := false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		out = _xform_aabb((node as MeshInstance3D).get_aabb(), t)
		has = true
	for c in node.get_children():
		var cb := _aabb(c, t)
		if cb.size == Vector3.ZERO:
			continue
		out = cb if not has else out.merge(cb)
		has = true
	return out


func _xform_aabb(box: AABB, xf: Transform3D) -> AABB:
	var out := AABB(xf * box.get_endpoint(0), Vector3.ZERO)
	for i in range(1, 8):
		out = out.expand(xf * box.get_endpoint(i))
	return out


func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n as AnimationPlayer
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
