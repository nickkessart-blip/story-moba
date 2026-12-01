class_name CameraRig
extends Camera3D
## Фиксированный MOBA-угол, камера плавно следует за целью.
## Тряска: короткая при смерти босса/колосса и тихий пульс при HP < 25%.
## Крипы и обычные удары камеру не трясут.

var target: Node3D
var offset := Vector3(0.0, 11.5, 8.5)
var pitch := -56.0
var follow_speed := 8.0

var _focus := Vector3.ZERO
var _trauma := 0.0
var _low_hp := 0.0
var _has_focus := false


func _ready() -> void:
	current = true
	projection = Camera3D.PROJECTION_PERSPECTIVE
	fov = 42.0
	rotation_degrees = Vector3(pitch, 0.0, 0.0)
	if target != null and is_instance_valid(target):
		_focus = target.global_position + offset
		_has_focus = true
		global_position = _focus
	EventBus.unit_died.connect(_on_unit_died)
	EventBus.unit_damaged.connect(_on_unit_damaged)


func _process(delta: float) -> void:
	if target != null and is_instance_valid(target):
		var want := target.global_position + offset
		if not _has_focus:
			_focus = want
			_has_focus = true
		var k := 1.0 - exp(-follow_speed * delta)
		_focus = _focus.lerp(want, clampf(k, 0.0, 1.0))

	_update_low_hp(delta)
	_trauma = maxf(_trauma - delta * 2.6, 0.0)

	var t := Time.get_ticks_msec() * 0.001
	var shake := Settings.shake
	var amp := _trauma * _trauma * 0.30 * shake
	if _low_hp > 0.001:
		amp += _low_hp * 0.032 * shake * (0.55 + 0.45 * sin(t * 4.4))
	var ox := sin(t * 37.0) * amp
	var oy := sin(t * 29.0 + 1.7) * amp * 0.55
	var oz := cos(t * 41.0) * amp * 0.75
	global_position = _focus + Vector3(ox, oy, oz)
	rotation_degrees = Vector3(
		pitch + sin(t * 23.0) * amp * 2.0,
		sin(t * 19.0 + 0.8) * amp * 1.2,
		sin(t * 31.0) * (_trauma * 0.35 + _low_hp * 0.05) * shake
	)


func _update_low_hp(delta: float) -> void:
	var want := 0.0
	if target != null and is_instance_valid(target) and target is Hero:
		var hero := target as Hero
		if hero.alive:
			var ratio := hero.hp / maxf(hero.max_hp, 1.0)
			want = clampf((0.25 - ratio) / 0.25, 0.0, 1.0)
	_low_hp = lerpf(_low_hp, want, clampf(delta * 3.5, 0.0, 1.0))


func _on_unit_died(unit: Node, _killer: Node) -> void:
	# Только боссы: обычные крипы и башни не должны дёргать камеру.
	if unit is Boss or unit is Colossus or (unit is Unit and (unit as Unit).is_in_group("boss")):
		_trauma = maxf(_trauma, 0.72)


func _on_unit_damaged(unit: Node, damage: float, _source: Node) -> void:
	# Лёгкий импульс только когда бьют героя под камерой; без постоянной тряски.
	if unit != target or not (unit is Hero):
		return
	var hero := unit as Hero
	var ratio := clampf(damage / maxf(hero.max_hp, 1.0), 0.0, 0.25)
	_trauma = maxf(_trauma, ratio * 1.2)
