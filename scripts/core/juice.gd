extends Node
## Микро-фидбек боя: цифры урона и короткий хитстоп.
## Автолоад: Juice.

var _last_number := 0
var _last_stop := 0
var _stopping := false


func damage_number(pos: Vector3, amount: float, crit: bool, kind := "hit") -> void:
	var now := Time.get_ticks_msec()
	if now - _last_number < 40:
		return
	_last_number = now
	if kind == "heal":
		_number_at(pos, "+%d" % int(amount), Color(0.48, 1.0, 0.55), 0.75, false)
		return
	var color := Color(1.0, 1.0, 1.0)
	var scale := 1.0
	if crit:
		color = Color(1.0, 0.82, 0.25)
		scale = 1.35
	elif kind == "player":
		color = Color(1.0, 0.40, 0.34)
	_number_at(pos, ("%d!" if crit else "%d") % int(amount), color, scale, true)


func heal_number(pos: Vector3, amount: float) -> void:
	if amount < 1.0:
		return
	damage_number(pos, amount, false, "heal")


func loot_number(pos: Vector3, amount: int) -> void:
	_number_at(pos, "+%d" % amount, Color(1.0, 0.84, 0.36), 0.85, true)


func _number_at(pos: Vector3, text: String, color: Color, scale: float, outline: bool) -> void:
	var parent := get_tree().current_scene
	if parent == null:
		return
	var label := Label3D.new()
	label.text = text
	label.font_size = int(48.0 * scale)
	label.outline_size = 12 if outline else 8
	label.pixel_size = 0.0035
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.modulate = color
	parent.add_child(label)
	label.global_position = pos
	var tween := parent.create_tween()
	tween.tween_property(label, "position:y", label.position.y + 1.1, 0.55)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 0.55)
	tween.tween_callback(label.queue_free)


func hitstop() -> void:
	if _stopping:
		return
	var now := Time.get_ticks_msec()
	if now - _last_stop < 140:
		return
	_last_stop = now
	_stopping = true
	Engine.time_scale = 0.3
	await get_tree().create_timer(0.04, true, false, true).timeout
	Engine.time_scale = 1.0
	_stopping = false


func _exit_tree() -> void:
	Engine.time_scale = 1.0
